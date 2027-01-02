class_name WithinReach
extends RefCounted
## Which late rows of the actions menu and the phone are close enough to be a goal (slice 1071).
## A new farm does not hear about the Loom or the wheel service on its first morning. A row shows
## once the farm can use it, is near it, has an open quest for it or has used it before, whoever did
## that. Almost every answer comes from saved state that only grows, or from the day. Credits and a low
## tank can go back, and then the day brings the row out for good. Only the showing changes: every key
## works as before.

const TABLE: StringName = &"within_reach"
## Rows that belong together and the quest counters that ask for them.
const GROUPS: Dictionary[StringName, StringName] = {
	&"place_stone": &"build", &"build_mode": &"build", &"build_next": &"build", &"build_rotate": &"build", &"build_remove": &"build", &"build_repair": &"build",
	&"check_block": &"blocks", &"block_stack": &"blocks",
	&"check_battery": &"battery",
	&"fuel_can": &"fuel", &"fuel_can_rack": &"fuel", &"dip_fuel_tank": &"fuel", &"calibrate_fuel_gauge": &"fuel",
	&"wheel_service": &"wheels",
	&"open_robots": &"robots",
	&"install_spool": &"spool",
	&"wrap_encoder": &"wrap",
	&"open_loom": &"loom",
	&"open_pets": &"pets",
	&"open_long_list": &"long_list",
	&"audit_report": &"audit",
	&"reliability": &"reliability",
}
const COUNTERS: Dictionary[StringName, Array] = {
	&"build": ["place_stone_piece", "place_structure"],
	&"blocks": ["blocks_found", "build_block_stack", "check_with_block:"],
	&"fuel": ["fuel_dip"],
	&"wheels": ["service_wheels"],
	&"spool": ["collect_spool", "slot_spool"],
	&"pets": ["pet_feed_hen"],
}


## False while the menu row `action` is too far off for `farm` to be a goal. An action with no group always shows.
static func shown(farm: Node, action: StringName) -> bool:
	return not GROUPS.has(action) or open(farm, GROUPS[action])


## As `shown`, for a whole group. "steering" has no row: it is the phone's drift card and its key.
static func open(farm: Node, group: StringName) -> bool:
	if _wanted(farm, COUNTERS.get(group, [])):
		return true
	match group:
		&"build":
			return _day(farm, "build") or farm.stone > 0 or not (farm.stone_pieces.is_empty() and farm.structures.is_empty() and farm.showpieces.is_empty())
		&"blocks":
			return not farm.found_blocks.is_empty()
		&"battery":
			return farm.owned_standards.has(farm.FM3_ID) or farm.tier1_unlocked or _counted(farm, [farm.BATTERY_CHECK_COUNT])
		&"fuel":
			return _day(farm, "fuel") or not farm.fuel_in_hand.is_empty() or _low_tank(farm)
		&"wheels":
			return farm.wheel_meters >= _number("wheel_share", 0.5) * farm.wheel_service_due_m()
		&"robots":
			return not farm.robots.is_empty() or _near_gate(farm, "robot_1")
		&"spool":
			return farm.optical_silk_spools > 0 or farm.relay_slotted or not farm.enclosures.is_empty()
		&"wrap":
			return farm.terracotta_wrap_open()
		&"loom":
			return farm.gossamer_link_unlocked() or _near_gate(farm, farm.LOOM_GATE)
		&"pets":
			return _day(farm, "pets") or farm.player_pets.values().any(func(book: Dictionary) -> bool: return not book.get("owned", {}).is_empty())
		&"long_list":
			return _day(farm, "long_list") or not farm.showpieces.is_empty() or farm.credits >= _number("long_list_share", 0.5) * _cheapest()
		&"audit":
			return _day(farm, "audit") or not farm.audit_log.is_empty()
		&"reliability":
			return not farm.cal_log.is_empty()
		&"steering":
			return _day(farm, "steering") or farm.quest_state.has("masa_pulling_to_starboard") or not (farm.cal_log.is_empty() and farm.field_calibrations.is_empty())
	return true


## Ideas in WHAT NOW? that only make sense once `player_id` has been on the farm for a few days.
static func ideas_open(farm: Node, player_id: String) -> bool:
	return _day(farm, "ideas") and not FirstDays.is_newcomer(farm, player_id)


## Places that keep offering work between visits, from the same quests and house calls that offer it.
static func recurring_places() -> Dictionary[String, bool]:
	var places: Dictionary[String, bool] = {}
	for call: Dictionary in HouseCall.rows():
		places[str(call.place)] = true
	for quest: Dictionary in QuestEngine.quests():
		if not (QuestEngine.is_daily(quest) or bool(quest.get("repeatable", false))):
			continue
		for step: Dictionary in quest.steps:
			var place: String = QuestGuide.place_of(quest.id, step.id)
			if place != "":
				places[place] = true
	return places


static func _number(path: String, fallback: float) -> float:
	return DataManager.get_number(TABLE, path, fallback)


static func _day(_farm: Node, key: String) -> bool:
	return GameClock.get_day_index() >= int(_number("days/" + key, 0.0))


static func _near_gate(farm: Node, gate: String) -> bool:
	return farm.lab_gate_open(gate) or farm.lab_level() >= farm.lab_gate_level(gate) - int(_number("lab_levels_before", 5.0))


static func _low_tank(farm: Node) -> bool:
	return farm.rover_fuel.values().any(func(liters: float) -> bool: return liters < _number("fuel_share", 0.5) * RoverFuel.TANK_L)


static func _cheapest() -> int:
	var prices: Array = Showpieces.ids().map(Showpieces.price)
	return prices.min() if not prices.is_empty() else 0


## Whether anyone on the farm has done one of `counters`.
static func _counted(farm: Node, counters: Array) -> bool:
	for counts: Dictionary in farm.action_counts.values():
		for counter: String in counters:
			if counts.keys().any(func(source: String) -> bool: return source.begins_with(counter)):
				return true
	return false


## Whether someone has done one of `counters`, or has an open quest that still asks for it. A "first" is
## always open and asks for nothing, so it does not count.
static func _wanted(farm: Node, counters: Array) -> bool:
	if counters.is_empty():
		return false
	if _counted(farm, counters):
		return true
	var books: Array = [farm.quest_state]
	books.append_array(farm.player_quest_state.values())
	for quest: Dictionary in QuestEngine.quests():
		if str(quest.get("kind", "")) == "first":
			continue
		for step: Variant in quest.get("steps", []):
			var counter: String = str(step.get("counter", "")) if step is Dictionary else ""
			if counter == "" or not counters.any(func(wanted: String) -> bool: return counter.begins_with(wanted)):
				continue
			for book: Dictionary in books:
				var entry: Variant = book.get(quest.id)
				if entry is Dictionary and int(entry.get("done", -1)) < 0 and not step.get("id", "") in entry.get("steps_done", []):
					return true
	return false
