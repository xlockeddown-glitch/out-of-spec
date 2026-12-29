class_name WalkAreaXp
extends RefCounted
## Skill XP for on-foot areas. The host pays whoever sent the command (`before` and `pay`, called
## by FarmCommands.execute for its own presses and a guest's), so a friend earns what the host does.
## Levels and cells have no command: the scene counts the host's own, and `walked` counts a guest's
## from the poses the host accepts. Air and the vent map are used on the presser's own screen: a
## guest says which (FarmCommands.use_walk_aid), and the host pays if they stand by it, once a visit.
## A guest's word for XP is never taken.

## What each solve pays: skill -> points. Every number is a [PLACEHOLDER].
const PAYS: Dictionary = {
	"valve_door": { "electrics": 1 },
	"switch_door": { "bypass": 1 },
	"plate_door": { "bypass": 1 },
	"fan": { "suit_ops": 2 },
	"rare_find": { "archaeology": 1 },  # a standard or decor in a cache
	"far_cache": { "scavenging": 5 },
	"heater": { "suit_ops": 1 },
	"mirror": { "electrics": 1, "navigation": 2 },  # the beam strikes a receiver
	"ladder": { "climbing": 2 },
	"winch": { "spelunking": 1 },  # each crank
	"frozen_door": { "bypass": 2 },
	"level": { "spelunking": 1 },
	"next_level": { "navigation": 1 },  # each level after the visit's first
	"refill": { "suit_ops": 1 },  # an air station or tank used
	"map": { "navigation": 3 },  # the vent map picked up
	"explored": { "navigation": 1, "spelunking": 1 },  # every EXPLORE_CELLS cells of the vent maze
}
const COMMANDS: Array[StringName] = [&"pull_walk_lever", &"loot_walk_cache", &"turn_walk_valve", &"pull_walk_switch", &"step_walk_plate"]
const EXPLORE_CELLS: int = 20
const FAR_CACHE: String = "c4"
const VENT_MAP: String = "vent_map"
## A guest who goes out and back in within this time of the visit's start is still on that visit,
## ms [PLACEHOLDER]: the host's own player has two scene changes to sit through.
const SAME_VISIT_MS: int = 10000

## The host's memory of its guests' visits: player id -> area id -> { "began": ms, "levels": Array, "cells": Dictionary, "used": Array }.
static var _visits: Dictionary = {}


## What the host's own player was paid for levels and map cells today, by area.
## Not saved: a loaded farm starts it again (forget).
static var _host_day: Dictionary = {}


## The host's own player came to `level` of `area_id`: the PAYS entries it earns now, once a day per place.
static func host_level(area_id: String, level: int, day: int) -> Array[String]:
	var paid: Dictionary = _host_paid(area_id, day)
	var levels: Array = paid["levels"]
	var earned: Array[String] = []
	if level in levels:
		return earned
	levels.append(level)
	earned.append("level")
	if levels.size() > 1:
		earned.append("next_level")
	return earned


## The host's own player has `visited` cells of the vent map this visit: whether the step they have just reached is
## new today, once a day per place.
static func host_explored(area_id: String, visited: int, day: int) -> bool:
	var paid: Dictionary = _host_paid(area_id, day)
	var step: int = visited / EXPLORE_CELLS
	if step <= int(paid["explored"]):
		return false
	paid["explored"] = step
	return true


## Save the last paid day in the area's counters. Older saves have no entry for the tank.
static func host_tank(area_id: String, tank: Vector2i, day: int, farm: Node = GameState) -> bool:
	var state: WalkAreaState = farm.walk_area_state(area_id)
	var key := tank_id(tank)
	if state.counters.get(key, -1) == day:
		return false
	state.counters[key] = day
	farm.save_walk_area(area_id, state)
	return true


static func _host_paid(area_id: String, day: int) -> Dictionary:
	if not _host_day.has(area_id) or _host_day[area_id]["day"] != day:
		_host_day[area_id] = { "day": day, "levels": [], "explored": 0 }
	return _host_day[area_id]


static func award(skill_id: String, points: int, player_id: String = "", farm: Node = GameState) -> void:
	if farm.skill_ids().has(skill_id):
		farm.give_skill_xp(skill_id, points, farm.local_player_id if player_id == "" else player_id)


## Pays one entry of PAYS to `player_id`.
static func award_for(what: String, player_id: String, farm: Node) -> void:
	for skill_id: String in PAYS[what]:
		award(skill_id, PAYS[what][skill_id], player_id, farm)


## What `pay` compares with, read before the command runs. {} for a command that pays nothing here.
static func before(farm: Node, player_id: String, action: StringName, arguments: Array) -> Dictionary:
	if not action in COMMANDS:
		return {}
	var state: WalkAreaState = farm.walk_area_state(arguments[0])
	if state == null:
		return {}
	return { "solved": state.solved, "carrying": farm.walk_heaters.get(player_id, "") == arguments[0] }


## Pays the sender for what the command solved. `was` is `before`'s answer, `result` the command's own.
static func pay(farm: Node, player_id: String, action: StringName, arguments: Array, was: Dictionary, result: Variant) -> void:
	if was.is_empty() or not result is String or result != "":
		return
	var state: WalkAreaState = farm.walk_area_state(arguments[0])
	var opened: bool = state.solved.size() > (was["solved"] as Array).size()
	for what: String in _solved(state.area, action, str(arguments[1]), opened, was["carrying"]):
		if what == "heater":
			# Saved with the area (WalkAreaState.heaters_paid), so a reload does not pay it again.
			var found: Array = state.heaters_paid.get_or_add(player_id, [])
			if str(arguments[1]) in found:
				continue  # a heater picked up again, after it thawed a door, is not a new find
			found.append(str(arguments[1]))
			farm.save_walk_area(state.area.id, state)
		award_for(what, player_id, farm)


## The entries of PAYS a command that went through earned.
static func _solved(area: WalkArea, action: StringName, object_id: String, opened: bool, carried: bool) -> Array[String]:
	match action:
		&"turn_walk_valve":
			return ["valve_door"] if opened else []
		&"pull_walk_switch":
			return ["switch_door"] if opened else []
		&"step_walk_plate":
			return ["plate_door"] if opened else []
		&"loot_walk_cache":
			return _found(area, object_id)
	var lever: Dictionary = area.lever_in(object_id)
	if not lever.is_empty():
		return ["fan"] if area.door_in(str(lever["door"])).get("look", "") == "fan" else []
	if area.door_kind(object_id) == "frozen":
		return ["frozen_door"] if opened else []
	match str(area.piece_in(object_id).get("kind", "")):
		"heater":
			return [] if carried else ["heater"]  # taking the one in hand again is no new find
		"mirror":
			return ["mirror"] if opened else []
		"ladder":
			return ["ladder"] if opened else []
		"winch":
			return ["winch"]
	return []


## A cache's own scavenging XP is GameState.loot_walk_cache's; this is what comes on top, whatever
## else the cache holds. A pickup (the lava crawl's breaker) gives nothing more.
static func _found(area: WalkArea, cache_id: String) -> Array[String]:
	var out: Array[String] = []
	var reward: Dictionary = area.cache_in(cache_id)["reward"]
	if reward.has("pickup"):
		return out
	if not reward.get("standards", []).is_empty() or not reward.get("decor", []).is_empty():
		out.append("rare_find")
	if area.id == VentMaze.ID and cache_id == FAR_CACHE:
		out.append("far_cache")
	return out


## Host: a guest's accepted pose in `area`. A level or cell new to the visit pays as the host's own
## does, but only where the way there is open now. `entering` is true when the guest was not in the area.
static func walked(farm: Node, player_id: String, area: WalkArea, at: Vector3, entering: bool, now_ms: int) -> void:
	if area.levels.is_empty() and area.id != VentMaze.ID:
		return
	var visit: Dictionary = _visit(player_id, area, entering, now_ms)
	var levels: Array = visit["levels"]
	var cells: Dictionary = visit["cells"]
	var cell: Vector2i = area.world_to_cell(at)
	var level: int = area.level_of(cell)
	var new_level: bool = level >= 0 and not level in levels
	if (cells.has(cell) and not new_level) or not farm.walk_area_state(area.id).reachable(area.spawn_cell).has(cell):
		return
	if new_level:
		levels.append(level)
		award_for("level", player_id, farm)
		if levels.size() > 1:
			award_for("next_level", player_id, farm)
	if not cells.has(cell):
		cells[cell] = true
		if area.id == VentMaze.ID and cells.size() % EXPLORE_CELLS == 0:
			award_for("explored", player_id, farm)


## The guest's visit to `area`, begun now when there is none or when they come in again long after.
static func _visit(player_id: String, area: WalkArea, entering: bool, now_ms: int) -> Dictionary:
	var visits: Dictionary = _visits.get_or_add(player_id, {})
	if not visits.has(area.id) or (entering and absi(now_ms - int(visits[area.id]["began"])) >= SAME_VISIT_MS):
		visits[area.id] = { "began": now_ms, "levels": [], "cells": { area.spawn_cell: true }, "used": [] }
	return visits[area.id]


## An air tank has no id of its own: its cell names it.
static func tank_id(cell: Vector2i) -> String:
	return "air:%s" % cell


## What `object_id` is, of the things a walker uses on their own screen: { "cell", "pays": an entry
## of PAYS }, or {}.
static func aid(area: WalkArea, object_id: String) -> Dictionary:
	var refill: Dictionary = area.refill_in(object_id)
	if not refill.is_empty():
		return { "cell": refill["cell"], "pays": "refill" }
	for cell: Vector2i in area.air_refills:
		if tank_id(cell) == object_id:
			return { "cell": cell, "pays": "refill" }
	var piece: Dictionary = area.piece_in(object_id)
	return { "cell": piece["cell"], "pays": "map" } if piece.get("kind", "") == "map" else {}


## Host: a guest standing by `object_id` used it. Each pays once a visit; how much air they had
## left is theirs to know, so it is not asked.
static func aid_used(farm: Node, player_id: String, area: WalkArea, object_id: String, now_ms: int) -> void:
	var used: Array = _visit(player_id, area, false, now_ms)["used"]
	if not object_id in used:
		used.append(object_id)
		award_for(aid(area, object_id)["pays"], player_id, farm)


## Forgets every guest's visit.
static func forget() -> void:
	_visits.clear()
	_host_day.clear()
