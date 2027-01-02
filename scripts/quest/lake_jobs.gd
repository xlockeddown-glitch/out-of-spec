class_name LakeJobs
extends SideRules
## The three farm jobs share the side book and its existing commands.

const HINT := 1 << 9
const SECTIONS: Dictionary[String, String] = {
	"the_lamp_that_sank": "res://scripts/ui/lake_overflow_section.gd",
	"a_nap_at_noon": "res://scripts/ui/umbra_blanket_section.gd",
	"how_much_moon_to_paint": "res://scripts/ui/umbra_crescent_section.gd",
}


static func tune(id: String, key: String) -> Variant:
	return DataManager.get_value(&"side_quests", "lake_jobs/%s/%s" % [id, key])


static func words(id: String, key: String, values: Dictionary = {}) -> String:
	return str(DataManager.get_value(&"side_quests", "quests/%s/%s" % [id, key])).format(values)


static func offered(farm: Node, id: String) -> bool:
	return farm.quest_state.has(id) and not QuestEngine.is_done(farm, id)


static func camp_problem(farm: Node, who: String, spot: Vector2) -> String:
	if farm.is_camping(who) or farm._in_transit.has(who) or not UmbraQuests.opened(farm):
		return SideCase.words("refused")
	return UmbraMeters.reach_problem(farm, who, spot)


static func reply(stage: String, found: int, line: String, value: float = 0.0) -> Dictionary:
	return {"right": true, "stage": stage, "found": found, "value": value, "line": line}


static func wrong(line: String) -> Dictionary:
	return {"right": false, "line": line, "hint": "", "hint_bit": HINT}


static func page(id: String, stage: String, lines: Array, choices: Dictionary, cost := false) -> Dictionary:
	return {"title": words(id, "title"), "lines": lines, "choices": choices,
		"action": &"side_step" if stage == "" else &"side_answer", "cost": cost}


static func open(parent: Node, id: String) -> void:
	SideCardUI.open_for(parent, id, SideCase.RULES[id].card)
