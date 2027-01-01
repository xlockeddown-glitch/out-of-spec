class_name WalkPuzzles
extends RefCounted
## The puzzles an on-foot area may carry (slice 323), as pure logic over a WalkAreaState:
## steam valves, a pressure-plate sequence and two-switch doors. A door one of them opens
## goes into `state.solved` (saved for good); what a visit has half done (plate progress,
## when a switch was pulled) is memory of the host's, kept here, never saved. Every
## number is a [PLACEHOLDER].

## How long a pulled switch stays held, s [PLACEHOLDER].
const HOLD_S: float = 10.0
const CLICK_BACK: String = "The plates click back."

## area id -> { "plates": { player id: { door id: how many in order } }, "switches": { switch id: host time s } }.
## Plate progress is each player's own; switches are shared (two players can hold a pair).
static var _visit: Dictionary = {}


## This visit's memory of an area (made when first asked for).
static func memory(area_id: String) -> Dictionary:
	if not _visit.has(area_id):
		_visit[area_id] = { "plates": {}, "switches": {} }
	return _visit[area_id]


## One player's plate progress in an area: door id -> how many in order.
static func plate_progress(area_id: String, player_id: String) -> Dictionary:
	var plates: Dictionary = memory(area_id)["plates"]
	if not plates.has(player_id):
		plates[player_id] = {}
	return plates[player_id]


## Forgets a visit's half-done puzzles (all areas when no id is given).
static func forget(area_id: String = "") -> void:
	if area_id == "":
		_visit.clear()
	else:
		_visit.erase(area_id)


## Forgets one player's half-done plate sequences in every area (they left an area or the game).
static func forget_player(player_id: String) -> void:
	for area_id: Variant in _visit:
		(_visit[area_id]["plates"] as Dictionary).erase(player_id)


## The thing an action works on in `area`, or {} (used by the host to check where a player stands).
static func target(area: WalkArea, action: StringName, object_id: String) -> Dictionary:
	match action:
		&"walk_mine_node":
			return area.node_in(object_id)
		&"loot_walk_cache":
			return area.cache_in(object_id)
		&"pull_walk_lever":
			return area.target_in(object_id)
		&"turn_walk_valve":
			return area.valve_in(object_id)
		&"step_walk_plate":
			return area.plate_in(object_id)
		&"pull_walk_switch":
			return area.switch_in(object_id)
		&"throw_walk_breaker":
			return area.breaker_in(object_id)
		&"enter_walk_keypad":
			return area.keypad_in(object_id)
		&"pry_walk_bulkhead":
			return area.bulkhead_in(object_id)
		&"read_walk_log":
			return area.log_in(object_id)
		&"use_walk_piece":
			return area.piece_in(object_id)
		&"lay_brick":
			return {"cell": Hairbreadth.CELLS.tower} if area.id == Hairbreadth.ID and object_id == BrickTower.SPOT else {}
		&"paint_boots", &"build_brick_piece":
			return TowerTop.target(area, action, object_id)
	return {}


## Which actions work on an object in an area, for the host's "in the area and close" check.
const AREA_ACTIONS: Array[StringName] = [&"walk_mine_node", &"loot_walk_cache", &"pull_walk_lever", &"turn_walk_valve", &"step_walk_plate", &"pull_walk_switch", &"use_walk_piece",
	&"throw_walk_breaker", &"enter_walk_keypad", &"pry_walk_bulkhead", &"read_walk_log", &"lay_brick", &"paint_boots", &"build_brick_piece"]


# --- Decor ------------------------------------------------------------------------

## "decor_vent_lamp" -> "a vent lamp".
static func decor_name(decor_id: String) -> String:
	var bare: String = decor_id.trim_prefix("decor_").replace("_", " ")
	return ("an " if bare.left(1) in ["a", "e", "i", "o", "u"] else "a ") + bare


## Why `raw` is not a saved decor_found dictionary (decor id -> whole count), or "".
static func decor_problem(raw: Variant) -> String:
	if not raw is Dictionary:
		return "'decor_found' is not a dictionary."
	for key: Variant in (raw as Dictionary):
		var count: Variant = (raw as Dictionary)[key]
		if not key is String or not (count is int or (count is float and is_finite(count) and count == floorf(count))) or count < 0:
			return "'decor_found' holds a bad entry."
	return ""


## What a cache gave, for the toast: "You take 250 CR, a rubidium reference and a vent lamp."
static func reward_text(reward: Dictionary) -> String:
	var bits: Array[String] = []
	if int(reward.get("credits", 0)) > 0:
		bits.append("%d CR" % int(reward["credits"]))
	# Slice 324: found items by display name (data/items.json; an ingredient by its own list's).
	for item_id: String in reward.get("items", {}):
		var item_name: String = Cooking.ingredient_name(item_id) if not Cooking.ingredient(item_id).is_empty() \
			else str(DataManager.get_value(&"items", "%s/display_name" % item_id, item_id.replace("_", " ").capitalize()))
		var count: int = int(reward["items"][item_id])
		bits.append(item_name if count == 1 else "%d × %s" % [count, item_name])
	for standard_id: Variant in reward.get("standards", []):
		bits.append("the " + str(standard_id).replace("_", " "))
	for decor_id: Variant in reward.get("decor", []):
		bits.append(decor_name(str(decor_id)))
	for recipe_id: Variant in reward.get("recipes", []):
		bits.append("the recipe for " + Cooking.dish_name(str(recipe_id)))
	return "You take " + (", ".join(bits) if not bits.is_empty() else "nothing") + "."


# --- Valves ----------------------------------------------------------------------

## True while every valve a valve door wants is at its wanted position.
static func valves_match(state: WalkAreaState, door_id: String) -> bool:
	for item: Dictionary in state.area.valve_doors:
		if str(item["door"]) != door_id:
			continue
		for valve_id: Variant in (item["want"] as Dictionary):
			if int(state.valve_pos.get(str(valve_id), 0)) != int(item["want"][valve_id]):
				return false
		return true
	return false


## Turns a valve one step (they cycle 0..states-1). A door whose valves now match is solved for good.
static func turn_valve(state: WalkAreaState, valve_id: String) -> String:
	var valve: Dictionary = state.area.valve_in(valve_id)
	if valve.is_empty():
		return "There is no valve '%s' here." % valve_id
	state.valve_pos[valve_id] = (int(state.valve_pos.get(valve_id, 0)) + 1) % maxi(1, int(valve["states"]))
	settle_valves(state)
	return ""


static func settle_valves(state: WalkAreaState) -> void:
	for item: Dictionary in state.area.valve_doors:
		var door_id: String = str(item["door"])
		if not door_id in state.solved and valves_match(state, door_id):
			state.solved.append(door_id)


# --- Plates ----------------------------------------------------------------------

## Steps on a plate (as `player_id`; each player has their own progress). The right next
## plate of a sequence counts; the first plate again starts it over at one; any other plate
## of it resets that door's progress and answers CLICK_BACK. The whole sequence solves the door.
static func step_plate(state: WalkAreaState, plate_id: String, player_id: String = "") -> String:
	if state.area.plate_in(plate_id).is_empty():
		return "There is no plate '%s' here." % plate_id
	var progress: Dictionary = plate_progress(state.area.id, player_id)
	var answer: String = ""
	for item: Dictionary in state.area.plate_doors:
		var door_id: String = str(item["door"])
		var sequence: Array = item["sequence"]
		if door_id in state.solved or not plate_id in sequence:
			continue
		var done: int = int(progress.get(door_id, 0))
		if str(sequence[done]) == plate_id:
			done += 1
			if done >= sequence.size():
				state.solved.append(door_id)
				done = 0
		elif str(sequence[0]) == plate_id:
			done = 1
		else:
			done = 0
			answer = CLICK_BACK
		progress[door_id] = done
	return answer


# --- Two-switch doors --------------------------------------------------------------

## Pulls a switch at host time `now_s`: it is held for HOLD_S. When both switches of a door are held
## at the same time the door is solved for good.
static func pull_switch(state: WalkAreaState, switch_id: String, now_s: float) -> String:
	var pulled: Dictionary = state.area.switch_in(switch_id)
	if pulled.is_empty():
		return "There is no switch '%s' here." % switch_id
	var stamps: Dictionary = memory(state.area.id)["switches"]
	stamps[switch_id] = now_s
	var door_id: String = str(pulled["door"])
	var held: int = 0
	for item: Dictionary in state.area.pair_switches:
		if str(item["door"]) == door_id and stamps.has(item["id"]) and now_s - float(stamps[item["id"]]) <= HOLD_S:
			held += 1
	if held >= 2 and not door_id in state.solved:
		state.solved.append(door_id)
	return ""


## Seconds a switch has left held at `now_s`, 0 when it let go.
static func held_left_s(area: WalkArea, switch_id: String, now_s: float) -> float:
	var stamps: Dictionary = memory(area.id)["switches"]
	if not stamps.has(switch_id):
		return 0.0
	return maxf(0.0, HOLD_S - (now_s - float(stamps[switch_id])))


## Fewest cell steps from `from` to `to` over what `state` lets a walker cross (ladders count
## as one step), or -1 when there is no way. Breadth first.
static func steps(state: WalkAreaState, from: Vector2i, to: Vector2i) -> int:
	var dist: Dictionary = { from: 0 }
	var todo: Array[Vector2i] = [from]
	var head: int = 0
	while head < todo.size():
		var at: Vector2i = todo[head]
		head += 1
		if at == to:
			return int(dist[at])
		var nexts: Array[Vector2i] = []
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			nexts.append(at + step)
		for ladder: Dictionary in state.area.ladders:
			if ladder["cell"] == at:
				nexts.append(ladder["to_cell"])
		for next: Vector2i in nexts:
			if not dist.has(next) and state.passable(next):
				dist[next] = int(dist[at]) + 1
				todo.append(next)
	return -1


## Seconds to walk the shortest way between a door's two switches at `speed_mps`; INF when
## it has no pair or no way. A solo two-switch door must fit in HOLD_S.
static func switch_run_s(state: WalkAreaState, door_id: String, speed_mps: float) -> float:
	var ends: Array[Vector2i] = []
	for item: Dictionary in state.area.pair_switches:
		if str(item["door"]) == door_id:
			ends.append(item["cell"])
	if ends.size() != 2:
		return INF
	var count: int = steps(state, ends[0], ends[1])
	return INF if count < 0 else float(count) * WalkArea.CELL_M / speed_mps
