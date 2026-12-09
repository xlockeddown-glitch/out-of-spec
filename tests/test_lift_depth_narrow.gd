extends RefCounted
## Slice 253: the outer moons and the belt have one repairable lift each, at depth 3.

const MOONS: String = MoonDepth.ZONE
const BELT: String = BeltDepth.ZONE
const TUBES: String = "lava_tubes"


func test_moons_and_belt_lift_only_at_depth_3() -> String:
	for zone: String in [MOONS, BELT]:
		if ZoneDepth.is_lift_depth(6, zone):
			return "%s depth 6 is still a lift depth." % zone
		if not ZoneDepth.is_lift_depth(3, zone):
			return "%s depth 3 is not a lift depth." % zone
	return ""


func test_other_lift_zones_are_unchanged() -> String:
	for depth: int in [3, 6]:
		if not ZoneDepth.is_lift_depth(depth, TUBES):
			return "Lava Tubes depth %d lost its lift." % depth
	for zone: String in [AquiferDepth.ZONE, MineDepth.ZONE, IceDepth.ZONE]:
		if not ZoneDepth.is_lift_depth(3, zone):
			return "%s depth 3 lost its lift." % zone
	for zone: String in [PolarDepth.ZONE, VallesDepth.ZONE]:
		if ZoneDepth.is_lift_depth(3, zone):
			return "%s depth 3 became a lift." % zone
	return ""


func test_saved_lifts_are_validated_against_it() -> String:
	for zone: String in [MOONS, BELT]:
		if ZoneDepth.lifts_problem({zone: [3, 6]}) == "":
			return "A saved lift at %s depth 6 was accepted." % zone
		if ZoneDepth.lifts_problem({zone: [3]}) != "":
			return "A saved lift at %s depth 3 was refused: %s" % [zone, ZoneDepth.lifts_problem({zone: [3]})]
	return ""


func _quest(zone: String, depth: int) -> Dictionary:
	return {
		"id": "q", "kind": "story", "giver": "orin", "title": "Test", "scope": "farm",
		"gates": {}, "offer": { "when": "always" },
		"steps": [{ "id": "fix", "text": "Repair the lift.", "check": "lift_repaired", "zone": zone, "depth": depth }],
		"rewards": {},
	}


func test_quests_naming_depth_6_are_refused() -> String:
	for zone: String in [MOONS, BELT]:
		if QuestEngine.data_problem(_quest(zone, 6)) == "":
			return "A lift_repaired step at %s depth 6 was accepted." % zone
		if QuestEngine.data_problem(_quest(zone, 3)) != "":
			return "A lift_repaired step at %s depth 3 was refused." % zone
		for when: String in ["lift_repaired", "not_lift_repaired"]:
			var quest: Dictionary = _quest(zone, 3)
			quest["offer"] = { "when": when, "zone": zone, "depth": 6 }
			if QuestEngine.data_problem(quest) == "":
				return "A %s offer at %s depth 6 was accepted." % [when, zone]
	return ""
