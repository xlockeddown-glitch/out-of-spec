class_name BuiltWheels
extends RefCounted

const TRAIL := "trail"
const ATV := "atv"
const MOTORCYCLE := "motorcycle"
const MINE_CART := "mine_cart"
const CART_SPEEDS_MPS := [10.0, 10.3, 10.6, 11.0]
const RIDES := {
	TRAIL: {
		"name": "Trail board",
		"speeds": {"path": 10.5, "open": 9.5, "limit": 11.5},
		"ranges": [1600, 1680, 1760, 1840],
		"parts": [
			{"id": "deck", "name": "Deck", "source": "brams_ore_run", "count": 1, "hint": "Take Bram's Ore Run"},
			{"id": "motor", "name": "Hub motor", "source": "to_the_click", "count": 1, "hint": "Park in Bram's bay for the wheel nuts"},
			{"id": "crystal", "name": "Drive crystal", "source": "mine_fissure", "count": 8, "hint": "Mine crystal fissures on the farm"},
			{"id": "tires", "name": "Fat tires", "source": "finds", "count": 12, "hint": "Mine fissures or dig seams by hand"},
		],
	},
	ATV: {
		"name": "ATV",
		"needs": TRAIL,
		"speeds": {"path": 12.0, "open": 11.5, "limit": 13.0, "hill_loss": 0.15},
		"ranges": [2400, 2560, 2720, 2880],
		"parts": [
			{"id": "frame", "name": "Frame", "source": "beacon_run", "count": 1, "hint": "Place Orin's beacons in the Lava Tubes"},
			{"id": "axles", "name": "Axles", "source": "away_mining", "count": 10, "hint": "Mine seams by hand in zones away from the farm"},
			{"id": "suspension", "name": "Suspension", "source": "dig", "count": 60, "hint": "Dig new ground on the farm"},
			{"id": "steering", "name": "Steering", "source": "calibrate_player", "count": 15, "hint": "Calibrate by hand once an instrument is halfway to due"},
			{"id": "battery", "name": "Battery pack", "source": "harvest_in_spec", "count": 20, "hint": "Harvest in-spec crops on the farm"},
		],
	},
	MOTORCYCLE: {
		"name": "Motorcycle",
		"needs": ATV,
		"speeds": {"path": 14.0, "open": 10.0, "limit": 15.0, "hill_loss": 0.4, "company": 0.92},
		"ranges": [3000, 3200, 3400, 3600],
		"parts": [
			{"id": "bike_frame", "name": "Frame", "source": "old_props", "count": 1, "hint": "Finish Old Props for Bram in the Colony Mine"},
			{"id": "bike_motor", "name": "Motor", "source": "cores", "count": 15, "hint": "Match and join split drill cores"},
			{"id": "bike_tires", "name": "Road tires", "source": "ride_distance", "count": 100, "hint": "Ride anything with wheels on roads and paths"},
			{"id": "bike_lamp", "name": "Headlamp", "source": "gnats", "count": 25, "hint": "Catch glow gnats at night and let them go at the jar tree"},
			{"id": "bike_sidecar", "name": "Sidecar", "source": "laundry", "count": 10, "hint": "Peg up loose laundry on the wash lines"},
		],
	},
	# Runs on a good push, so it has no range. A better grade gives it a little more speed.
	MINE_CART: {
		"name": "Mine cart",
		"needs": TRAIL,
		"speeds": {"path": CART_SPEEDS_MPS[0], "open": CART_SPEEDS_MPS[0], "limit": 12.0},
		"tops": CART_SPEEDS_MPS,
		"ranges": [0, 0, 0, 0],
		"parts": [
			{"id": "cart_tub", "name": "Tub", "source": "the_gate_key", "count": 1, "hint": "Mine two Lava Tubes fissures for The Gate Key"},
			{"id": "cart_wheels", "name": "Flanged wheels", "source": "take_mine_find", "count": 20, "hint": "Pick up finds in the Colony Mine"},
			{"id": "cart_brake", "name": "Brake", "source": "shore_room", "count": 8, "hint": "Shore up rockfalls in the Colony Mine"},
			{"id": "cart_bars", "name": "Handlebars", "source": "night_shift_in_the_mine", "count": 1, "hint": "Camp and take a find for Night Shift in the Mine"},
		],
	},
}
const DIGGER := "digger"
const NO_DIGGER := "No digger on this tractor. Get out and use the shovel, or build one at Bram's."
const TOOLS := {
	DIGGER: {"name": "Digger", "parts": [
		{"id": "bucket", "name": "Bucket", "source": "dig", "count": 40, "hint": "Dig new ground, with the shovel or anything else"},
		{"id": "teeth", "name": "Bucket teeth", "source": "dig_pocket", "count": 3, "hint": "Dig up ore pockets"},
		{"id": "arm", "name": "Arm", "source": "mine_fissure", "count": 15, "hint": "Mine crystal fissures on the farm"},
		{"id": "hoses", "name": "Hoses", "source": "short_measure", "count": 1, "hint": "Sort out the short measure at Bram's"},
	]},
}
## Sources that wait for the Colony Mine's gate.
const NEEDS_THE_MINE := ["the_gate_key", "old_props", "take_mine_find", "shore_room", "night_shift_in_the_mine"]
const GRADES := ["Standard", "Good", "Fine", "Reference"]


static func count(farm: Node, who: String, source: String) -> int:
	match source:
		"dig_pocket":
			# Old farms recorded only finds that paid Prospecting XP.
			return farm.action_count(source, who) + farm.action_count(ProspectRules.source_of(source), who)
		"short_measure":
			return int(QuestEngine.is_done(farm, source))
		"brams_ore_run":
			return int(QuestEngine.is_done(farm, source, who))
		"beacon_run", "old_props", "the_gate_key", "night_shift_in_the_mine":
			return int(QuestEngine.is_done(farm, source))
		"cores", "laundry":
			var prefix: String = "core_" if source == "cores" else "wash_"
			var joined: int = 0
			for rarity: String in ["common", "uncommon", "rare", "legendary"]:
				joined += farm.action_count(prefix + rarity, who)
			return joined
		"gnats":
			# The action count is one per trip to the tree, whatever was in the jar.
			return farm.gnat_books.get(who, {}).get("total", 0)
		"away_mining":
			var away_total: int = 0
			for area: String in HandMining.NODES:
				for node: Dictionary in HandMining.NODES[area]:
					away_total += farm.action_count(node.source, who)
			return away_total
		"to_the_click":
			for player: String in farm.action_counts:
				if farm.action_count("service_wheels", player) > 0:
					return 1
			return int(QuestEngine.is_done(farm, source))
		"finds":
			# A tube seam counts twice. It already earned both the fissure and hand counts.
			var total: int = farm.action_count("mine_fissure", who)
			for nodes: Array in HandMining.NODES.values():
				for node: Dictionary in nodes:
					total += farm.action_count(node.source, who)
			return total
	return farm.action_count(source, who)


static func ore_run() -> Dictionary:
	return DataManager.get_record(&"quests", "brams_ore_run", "quests")


static func hint(farm: Node, who: String, part: Dictionary) -> String:
	if part.source == "brams_ore_run":
		var quest: Dictionary = ore_run()
		var entry: Dictionary = farm.player_quest_state.get(who, {}).get(quest.id, {})
		if not entry.is_empty():
			var progress_now: Array[int] = QuestEngine.step_progress(farm, quest.steps[0], entry, [who], who)
			return "Ore Run: %d of %d fissures" % progress_now
		if farm.lab_level() < quest.gates.lab_level:
			return "Reach lab level %d for Bram's Ore Run" % quest.gates.lab_level
	if part.source == "beacon_run":
		var beacon: Dictionary = DataManager.get_record(&"quests", "beacon_run", "quests")
		var need_level: int = int(beacon.get("gates", {}).get("lab_level", 5))
		if farm.lab_level() < need_level:
			return "Reach lab level %d for Beacon Run" % need_level
	if part.source in NEEDS_THE_MINE and not QuestEngine.is_done(farm, "the_gate_key"):
		var key_level: int = _quest_level("the_gate_key")
		if farm.lab_level() < key_level:
			return "Reach lab level %d for The Gate Key" % key_level
		return part.hint if part.source == "the_gate_key" else "Finish The Gate Key for Bram first"
	if part.source == "night_shift_in_the_mine" and not farm.quest_state.has(part.source):
		var shift: Dictionary = DataManager.get_record(&"quests", part.source, "quests")
		if farm.lab_level() < shift.gates.lab_level:
			return "Reach lab level %d for Night Shift in the Mine" % shift.gates.lab_level
		if not QuestEngine.offer_holds(farm, shift.offer, []):
			return "Visit the Colony Mine first for Night Shift in the Mine"
	if part.source == "old_props":
		var props_level: int = _quest_level("old_props")
		if farm.lab_level() < props_level:
			return "Reach lab level %d for Old Props" % props_level
	if part.source == "to_the_click" and not farm.wheels_due():
		return "The nuts are due after %s m more driving" % SP811.integer(ceili(farm.wheel_service_due_m() - farm.wheel_meters))
	if ShownFirst.PART_GAMES.has(part.source) and not ShownFirst.known(farm, ShownFirst.PART_GAMES[part.source]):
		return ShownFirst.part_hint(farm, part.source)
	return part.hint


static func _quest_level(id: String) -> int:
	return int(DataManager.get_record(&"quests", id, "quests").get("gates", {}).get("lab_level", 0))


## The name in the middle of a sentence. ATV keeps its capitals.
static func label(kind: String) -> String:
	var name: String = plan(kind).name
	return name if name == name.to_upper() else name.to_lower()


static func unlocked(farm: Node, who: String, kind: String) -> bool:
	var needs: String = plan(kind).get("needs", "")
	return needs == "" or FirstWheels.owns(farm.rides, who, needs)


static func plan(kind: String) -> Dictionary:
	return TOOLS[kind] if kind in TOOLS else RIDES[kind]


## Clockwise from north. The aimed cell always goes first.
static func row(at: Vector2i, heading: int, grade: int) -> Array[Vector2i]:
	var right: Vector2i = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP][heading]
	var cells: Array[Vector2i] = [at]
	if grade >= 1:
		cells.append(at + right)
	if grade >= 2:
		cells.append(at - right)
	return cells


static func progress(farm: Node, who: String, kind: String = TRAIL) -> Dictionary:
	var have: Dictionary = {}
	for part: Dictionary in plan(kind).parts:
		have[part.id] = mini(part.count, count(farm, who, part.source))
	return have


static func earned(have: Dictionary, kind: String = TRAIL) -> int:
	var total: int = 0
	for part: Dictionary in plan(kind).parts:
		total += int(have[part.id] == part.count)
	return total


static func news(before: Dictionary, after: Dictionary, kind: String = TRAIL) -> Array[String]:
	var lines: Array[String] = []
	var quiet: String = ""
	var ride: Dictionary = plan(kind)
	for part: Dictionary in ride.parts:
		var n: int = after[part.id]
		if n <= before.get(part.id, n):
			continue
		if n == part.count:
			lines.append("%s earned. %d of %d parts for the %s." % [part.name, earned(after, kind), ride.parts.size(), label(kind)])
		else:
			quiet = "%s %d of %d" % [part.name, n, part.count]
	if lines.is_empty() and quiet != "":
		lines.append(quiet)
	return lines


## Each scene starts with what is already in the book. Walk areas have no phone.
class Watch extends Node:
	var _before: Dictionary
	var _earned: Callable
	var _quiet: Callable

	func _init(got: Callable, progress_line: Callable) -> void:
		_earned = got
		_quiet = progress_line

	func _ready() -> void:
		_reset()
		GameState.farm_loaded.connect(_reset)
		# Wait for both counts of a tube find, and any quest that finished with it.
		GameState.skill_xp_changed.connect(_compare.unbind(2), CONNECT_DEFERRED)
		GameState.quests_changed.connect(_compare, CONNECT_DEFERRED)
		GameState.pockets_changed.connect(_compare, CONNECT_DEFERRED)

	func _reset() -> void:
		for kind: String in RIDES:
			_before[kind] = BuiltWheels.progress(GameState, GameState.local_player_id, kind)
		_before[DIGGER] = BuiltWheels.progress(GameState, GameState.local_player_id, DIGGER)

	func _compare() -> void:
		var who: String = GameState.local_player_id
		if not is_inside_tree():
			return
		var announced := false
		for kind: String in RIDES:
			if FirstWheels.owns(GameState.rides, who, kind):
				continue
			if not BuiltWheels.unlocked(GameState, who, kind):
				_before[kind] = BuiltWheels.progress(GameState, who, kind)
				continue
			announced = _check(who, kind, announced) or announced
		if who not in GameState.diggers:
			_check(who, DIGGER, announced)

	func _check(who: String, kind: String, announced: bool) -> bool:
		var now: Dictionary = BuiltWheels.progress(GameState, who, kind)
		var before: Dictionary = _before[kind]
		if now == before:
			return false
		var gained := BuiltWheels.earned(now, kind) > BuiltWheels.earned(before, kind)
		var lines: Array[String] = BuiltWheels.news(before, now, kind)
		_before[kind] = now
		if not lines.is_empty() and (gained or not announced):
			(_earned if gained else _quiet).call("  ".join(lines))
		return gained


static func valid(rows: Dictionary, built: Dictionary) -> bool:
	if built.size() > rows.size():
		return false
	for who: Variant in built:
		var rides: Variant = built[who]
		if not who is String or not rows.has(who) or not rides is Dictionary or rides.is_empty() or rides.size() > RIDES.size():
			return false
		for kind: Variant in rides:
			if not kind is String or not RIDES.has(kind) or kind not in rows[who].owned:
				return false
			var needs: String = RIDES[kind].get("needs", "")
			if needs != "" and needs not in rows[who].owned:
				return false
			var pair: Variant = rides[kind]
			if not pair is Array or pair.size() != 2 or not pair[0] is int or pair[0] < 0 or pair[0] >= GRADES.size():
				return false
			if not pair[1] is float or not is_finite(pair[1]) or pair[1] < 0 or pair[1] > RIDES[kind].ranges[pair[0]]:
				return false
	for who: String in rows:
		for kind: String in rows[who].owned:
			if kind in RIDES and not built.get(who, {}).has(kind):
				return false
	return true
