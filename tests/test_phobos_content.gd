extends RefCounted
## Slice 172: verifies Phobos retains its native species, daily finds, and quest
## coverage (compare with the other zones in docs/decisions.md).


func test_phobos_is_playable_and_lists_tarantulas() -> String:
	if not ZoneData.has_zone(&"phobos"):
		return "data/zones.json is missing the phobos row."
	if not ZoneData.is_playable(&"phobos"):
		return "Phobos must remain playable with a valid hub_scene."
	var finds: Variant = ZoneData.zone(&"phobos").get("finds", [])
	if not finds is Array or not "tarantulas" in (finds as Array):
		return "Phobos zone row must list tarantulas in finds."
	return ""


func test_phobos_has_native_species_and_service_tunnel_strays() -> String:
	var native: Array[String] = []
	for row: Dictionary in DataManager.get_records(&"tarantula_species"):
		if str(row.get("found_in", "")) == Shuttle.PHOBOS:
			native.append(str(row.get("id", "")))
	if native.is_empty():
		return "No species in data/tarantula_species.json has found_in == 'phobos'."
	if not DataManager.has_record(&"tarantula_species", &"banded_regolith_runner"):
		return "Expected banded_regolith_runner in data/tarantula_species.json."
	if PhobosServiceTunnel.STRAY_COUNT <= 0:
		return "PhobosServiceTunnel.STRAY_COUNT must be positive."
	var picked: Array[int] = PhobosServiceTunnel.stray_indices_for_day(1)
	if picked.size() != PhobosServiceTunnel.STRAY_COUNT:
		return "Expected %d daily strays in PhobosServiceTunnel, got %d." % [PhobosServiceTunnel.STRAY_COUNT, picked.size()]
	return ""


func test_phobos_has_depth_finds() -> String:
	if PhobosDepth.ZONE != Shuttle.PHOBOS or PhobosDepth.MAX_DEPTH < 1:
		return "PhobosDepth must target phobos with MAX_DEPTH >= 1."
	if PhobosDepth.KINDS.is_empty():
		return "PhobosDepth.KINDS must not be empty."
	for kind: String in PhobosDepth.KINDS:
		if not PhobosDepth.REWARDS.has(kind):
			return "PhobosDepth.REWARDS is missing kind '%s'." % kind
	var layout: Dictionary = PhobosDepth.layout(424242, 1)
	var finds: Variant = layout.get("finds", [])
	if not finds is Array or (finds as Array).is_empty():
		return "PhobosDepth.layout(424242, 1) produced no finds."
	if (finds as Array).size() < PhobosDepth.MIN_FINDS or (finds as Array).size() > PhobosDepth.MAX_FINDS:
		return "PhobosDepth find count %d outside [%d, %d]." % [(finds as Array).size(), PhobosDepth.MIN_FINDS, PhobosDepth.MAX_FINDS]
	return ""


func test_phobos_has_quest_coverage() -> String:
	if not DataManager.has_record(&"quests", &"strays", "quests"):
		return "data/quests.json is missing the 'strays' quest for Phobos."
	var strays: Dictionary = DataManager.get_record(&"quests", &"strays", "quests")
	var offer: Variant = strays.get("offer", {})
	if not offer is Dictionary or str((offer as Dictionary).get("counter", "")) != "reached_phobos":
		return "Quest 'strays' must be offered on reached_phobos."
	var has_catch_step: bool = false
	for step: Variant in strays.get("steps", []):
		if step is Dictionary and str((step as Dictionary).get("counter", "")) == "catch_stray":
			has_catch_step = true
	if not has_catch_step:
		return "Quest 'strays' must include a catch_stray step."

	if not DataManager.has_record(&"quests", &"larder", "quests"):
		return "data/quests.json is missing the 'larder' quest for Phobos."
	var larder: Dictionary = DataManager.get_record(&"quests", &"larder", "quests")
	var has_fly_step: bool = false
	for step: Variant in larder.get("steps", []):
		if step is Dictionary and str((step as Dictionary).get("counter", "")) == "reached_phobos":
			has_fly_step = true
	if not has_fly_step:
		return "Quest 'larder' must include a reached_phobos step."
	return ""
