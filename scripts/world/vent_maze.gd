class_name VentMaze
extends RefCounted
## Old utility ducts below the mine. All dimensions, placements and rewards [PLACEHOLDER].

const ID: String = "vent_maze"
const HUB_HATCH_CELL := Vector2i(11, 13)
const WIDTH: int = 25
const HEIGHT: int = 17
const HATCH := Vector2i(1, 1)
const SPAWN := Vector2i(2, 1)
const STEPS: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
const BRAID: float = 0.12
const FAN_AT: Array[float] = [0.30, 0.82]
const FAN_TOLERANCE: float = 0.08
const PATCH_AT: Array[float] = [0.15, 0.52, 0.90]
const RADIUS: int = 3
## Shortest solution the air tanks can sit on [PLACEHOLDER]. The first tank's index is
## round(length * 0.15) - RADIUS - 1, which stays past the spawn only from this length up.
const MIN_PATH: int = 30
## Layout retries before giving up loudly instead of hanging [PLACEHOLDER].
const MAX_TRIES: int = 200
const AIR_S: float = 40.0
const MAP_AT: float = 0.35
const CACHE_AT: Array[float] = [0.2, 0.45, 0.65, 0.85]
const CREDITS: Array[int] = [30, 40, 50, 60, 250]
const PERIOD_S: float = 10.0
const ON_S: float = 3.0
const WARN_S: float = 1.5
const BLAST_START: float = 0.45
const BLAST_END: float = 0.70

const KEPT_SEEDS: int = 4
static var _areas: Dictionary = {}


static func hub_position() -> Vector3:
	return TunnelRock.at_in(MineDepth.hub_grid(), HUB_HATCH_CELL)


static func near_hub_hatch(at: Vector3) -> bool:
	var there: Vector3 = hub_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


static func for_seed(seed_value: int) -> WalkArea:
	if not _areas.has(seed_value):
		var area: WalkArea = build(seed_value)
		var fault: String = area.problem()
		if fault != "":
			push_error("VentMaze seed %d: %s" % [seed_value, fault])
		if _areas.size() >= KEPT_SEEDS:
			_areas.erase(_areas.keys()[0])
		_areas[seed_value] = area
	return _areas[seed_value]


## Continue the same private RNG stream if a braid leaves too few branches, bypasses a gate,
## or the visit checks (problem, a safe entrance, a tank before each patch) fail.
static func build(seed_value: int) -> WalkArea:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var area := WalkArea.new()
	area.id = ID
	area.title = "VENT MAZE"
	area.hatch_cell = HATCH
	area.spawn_cell = SPAWN
	area.exit_scene = SceneSwitcher.MINE_SCENE
	area.exit_text = "Back up the service hatch"
	area.hazards.air = true
	area.hazards.dark = true
	area.pets_allowed = false
	area.air_limit_s = AIR_S
	var ready := false
	var tries: int = 0
	while not ready and tries < MAX_TRIES:
		tries += 1
		_clear_layout(area)
		ready = _layout(area, rng) and area.problem() == "" and _safe_entrance(area) and _tanks_before_patches(area)
	if not ready:
		push_error("VentMaze seed %d: no valid layout in %d tries" % [seed_value, MAX_TRIES])
	return area


static func _clear_layout(area: WalkArea) -> void:
	area.doors.clear()
	area.levers.clear()
	area.caches.clear()
	area.pieces.clear()
	area.rows.clear()
	area.thin_air.clear()
	area.air_refills.clear()
	area.blast = {}


## Carve depth first, forcing the first step east through spawn. Prefer short loops
## between passages at similar depths so the main trunk keeps its choke points.
static func _carve(rng: RandomNumberGenerator) -> Dictionary:
	var stack: Array[Vector2i] = [HATCH, Vector2i(3, 1)]
	var cells: Dictionary = { HATCH: 0, SPAWN: 1, stack.back(): 2 }
	while not stack.is_empty():
		var at: Vector2i = stack.back()
		var choices: Array[Vector2i] = []
		for step: Vector2i in STEPS:
			var dest: Vector2i = at + step * 2
			if dest.x > 0 and dest.x < WIDTH - 1 and dest.y > 0 and dest.y < HEIGHT - 1 and not cells.has(dest):
				choices.append(step)
		if choices.is_empty():
			stack.pop_back()
		else:
			var direction: Vector2i = choices[rng.randi_range(0, choices.size() - 1)]
			cells[at + direction] = cells[at] + 1
			cells[at + direction * 2] = cells[at] + 2
			stack.append(at + direction * 2)
	var walls: Array[Vector2i] = []
	var cost: Dictionary = {}
	for y: int in range(1, HEIGHT, 2):
		for x: int in range(1, WIDTH, 2):
			var at := Vector2i(x, y)
			for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
				var other: Vector2i = at + step * 2
				if cells.has(other) and not cells.has(at + step) and _degree(cells, at) > 1 and _degree(cells, other) > 1:
					walls.append(at + step)
					cost[at + step] = absi(cells[at] - cells[other]) + rng.randf()
	walls.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return cost[a] < cost[b])
	var count: int = roundi(((WIDTH >> 1) - 1) * ((HEIGHT >> 1) - 1) * BRAID)
	for i: int in mini(count, walls.size()):
		cells[walls[i]] = 0
	return cells


## BFS in insertion order. Optional cut tests a fan, optional radius paints an air patch.
static func _distances(cells: Dictionary, start: Vector2i, cut: Vector2i = Vector2i.ZERO, radius: int = WIDTH * HEIGHT) -> Dictionary:
	var distances: Dictionary = { start: 0 }
	var queue: Array[Vector2i] = [start]
	var i: int = 0
	while i < queue.size():
		var at: Vector2i = queue[i]
		i += 1
		if distances[at] >= radius:
			break
		for step: Vector2i in STEPS:
			var next: Vector2i = at + step
			if next != cut and cells.has(next) and not distances.has(next):
				distances[next] = distances[at] + 1
				queue.append(next)
	return distances


static func _degree(cells: Dictionary, at: Vector2i) -> int:
	var count: int = 0
	for step: Vector2i in STEPS:
		if cells.has(at + step):
			count += 1
	return count


static func _layout(area: WalkArea, rng: RandomNumberGenerator) -> bool:
	var cells: Dictionary = _carve(rng)
	var distances: Dictionary = _distances(cells, SPAWN)
	var far: Vector2i = distances.keys().back()
	var length: int = distances[far]
	var ends: Array[Vector2i] = []
	for cell: Vector2i in distances:
		if cell != HATCH and cell != far and _degree(cells, cell) == 1:
			ends.append(cell)
	if _degree(cells, far) != 1 or ends.size() < CACHE_AT.size() + 1 or length < MIN_PATH:
		return false
	var path: Array[Vector2i] = [far]
	while path[0] != SPAWN:
		for step: Vector2i in STEPS:
			var prev: Vector2i = path[0] + step
			if distances.get(prev, -1) == distances[path[0]] - 1:
				path.push_front(prev)
				break
	var tanks: Array[Vector2i] = []
	for fraction: float in PATCH_AT:
		var index: int = roundi(length * fraction) - RADIUS - 1
		if index < 1:
			return false
		tanks.append(path[index])
	var last: int = length - 1
	assert(last >= 1)
	if last < 1:
		return false
	tanks.append(path[last])
	var sides: Array[Dictionary] = []
	for fraction: float in FAN_AT:
		var target: int = roundi(length * fraction)
		for offset: int in range(1 + roundi(length * FAN_TOLERANCE)):
			for index: int in [target - offset, target + offset]:
				var gate: Vector2i = path[index]
				if gate in tanks or _degree(cells, gate) != 2:
					continue
				var side: Dictionary = _distances(cells, SPAWN, gate)
				if not side.has(far):
					area.doors.append({ "id": "d%d" % sides.size(), "cell": gate, "look": "fan" })
					sides.append(side)
					break
			if area.doors.size() > FAN_AT.find(fraction):
				break
		if area.doors.size() <= FAN_AT.find(fraction):
			return false
	var corridor: Array[Vector2i] = _corridor(area, path, tanks)
	if corridor.is_empty():
		return false
	area.blast = { "cells": corridor, "reset": path[path.find(corridor[0]) - 1],
		"period_s": PERIOD_S, "on_s": ON_S, "warn_s": WARN_S }
	area.air_refills = tanks
	for fraction: float in PATCH_AT:
		var center: Vector2i = path[roundi(length * fraction)]
		area.pieces.append({ "id": "thin%d" % area.pieces.size(), "kind": "thin_air", "cell": center })
		for cell: Vector2i in _distances(cells, center, Vector2i.ZERO, RADIUS):
			area.thin_air[cell] = true
	for i: int in sides.size():
		var index: int = path.find(area.doors[i].cell)
		var switch_cell: Vector2i = path[index - 1]
		while switch_cell in tanks or switch_cell in corridor:
			index -= 1
			switch_cell = path[index - 1]
		if ends.size() > CACHE_AT.size() + 1:
			for cell: Vector2i in ends:
				if sides[i].has(cell):
					switch_cell = cell
					ends.erase(cell)
					break
		area.levers.append({ "id": "l%d" % i, "door": area.doors[i].id, "cell": switch_cell })
	area.pieces.append({ "id": "vent_map", "kind": "map", "cell": _take_end(ends, distances, length * MAP_AT) })
	for i: int in CREDITS.size():
		var cell: Vector2i = far if i == CACHE_AT.size() else _take_end(ends, distances, length * CACHE_AT[i])
		area.caches.append({ "id": "c%d" % i, "cell": cell, "reward": { "credits": CREDITS[i] } })
	for y: int in HEIGHT:
		var row: String = ""
		for x: int in WIDTH:
			row += "." if cells.has(Vector2i(x, y)) else "#"
		area.rows.append(row)
	return true


static func _take_end(ends: Array[Vector2i], distances: Dictionary, target: float) -> Vector2i:
	var best: Vector2i = ends[0]
	for cell: Vector2i in ends:
		if absf(distances[cell] - target) < absf(distances[best] - target):
			best = cell
	ends.erase(best)
	return best


static func _safe_entrance(area: WalkArea) -> bool:
	return not area.thin_air.has(area.spawn_cell) and not area.thin_air.has(area.hatch_cell)


## The cell just before each thin-air run on the opened solution is a tank.
static func _tanks_before_patches(area: WalkArea) -> bool:
	if area.caches.is_empty():
		return false
	var state := WalkAreaState.new(area)
	var reach: Dictionary = state.reachable(area.spawn_cell)
	var before: int = -1
	while before != state.levers.size():
		before = state.levers.size()
		for lever: Dictionary in area.levers:
			if reach.has(lever.cell) and str(lever.id) not in state.levers:
				state.pull_lever(str(lever.id))
		reach = state.reachable(area.spawn_cell)
	var far: Vector2i = area.cache_in("c4").cell
	var distances: Dictionary = { area.spawn_cell: 0 }
	var queue: Array[Vector2i] = [area.spawn_cell]
	var i: int = 0
	while i < queue.size():
		var at: Vector2i = queue[i]
		i += 1
		for step: Vector2i in STEPS:
			var next: Vector2i = at + step
			if state.passable(next) and not distances.has(next):
				distances[next] = distances[at] + 1
				queue.append(next)
	if not distances.has(far):
		return false
	var path: Array[Vector2i] = [far]
	while path[0] != area.spawn_cell:
		var stepped := false
		for step: Vector2i in STEPS:
			var prev: Vector2i = path[0] + step
			if distances.get(prev, -1) == distances[path[0]] - 1:
				path.push_front(prev)
				stepped = true
				break
		if not stepped:
			return false
	var in_patch := false
	for j: int in path.size():
		if area.thin_air.has(path[j]):
			if not in_patch and (j == 0 or path[j - 1] not in area.air_refills):
				return false
			in_patch = true
		else:
			in_patch = false
	return true


static func _corridor(area: WalkArea, path: Array[Vector2i], tanks: Array[Vector2i]) -> Array[Vector2i]:
	var length: int = path.size() - 1
	for count: int in [4, 3]:
		var first: int = ceili(length * BLAST_START) if count == 4 else 1
		var last: int = floori(length * BLAST_END) if count == 4 else length - 1
		for i: int in range(first, last - count + 2):
			var run: Array[Vector2i] = path.slice(i, i + count)
			if (run[0] - run[-1]).length_squared() != (count - 1) * (count - 1):
				continue
			## The cell before the run is where the blast drops the walker, so it must not be a fan.
			if area.door_at(path[i - 1]) == "" and run.all(func(cell: Vector2i) -> bool: return area.door_at(cell) == "" and cell not in tanks):
				return run
	return []
