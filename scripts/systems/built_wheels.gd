class_name BuiltWheels
extends RefCounted

const TRAIL := "trail"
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
	if part.source == "to_the_click" and not farm.wheels_due():
		return "The nuts are due after %s m more driving" % SP811.integer(ceili(farm.wheel_service_due_m() - farm.wheel_meters))
	return part.hint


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
			lines.append("%s earned. %d of %d parts for the %s." % [part.name, earned(after, kind), ride.parts.size(), ride.name.to_lower()])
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
		for kind: String in [TRAIL, DIGGER]:
			_before[kind] = BuiltWheels.progress(GameState, GameState.local_player_id, kind)

	func _compare() -> void:
		var who: String = GameState.local_player_id
		if not is_inside_tree():
			return
		var announced := false
		if not FirstWheels.owns(GameState.rides, who, TRAIL):
			announced = _check(who, TRAIL, false)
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
