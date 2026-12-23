class_name IceDepth
extends RefCounted
## The Polar Ice Caves (docs/design/zones.md section 13, build steps 15 and 16): the hub,
## four depths, a lift and the cold. Laid out from the same hash (ZoneDepth.stream) on the
## same 24 by 22 grid of 3 m cells, so the tunnels scene, the rover's hold and the host's checks
## work unchanged. Pure rules and words; the props are the scene's, the cold stamps are
## GameState's (`cold_since`, saved and synced). Every number and name here is a [PLACEHOLDER].
##
## The cold (zones doc section 5): time spent in the caves cools the player's pack. Cold is a
## percentage, 0 to 100, a pure function of the game time since the player came in (or last
## bought a heater). Past COLD_THRESHOLD the instruments drift: steering-encoder and tire-gauge
## wear on a rover driven in the caves is multiplied by DRIFT_MULTIPLIER. Nothing else changes.
## A heater cartridge (the hub crate, credits) resets it; leaving the caves pauses it
## (back within the grace it resumes; later, after a rescue or on a new day it starts from 0).
## Slick ice and white-out are IceSlick. The deep caverns start at depth 2 (build step 16).

const ZONE: String = "ice_caves"
## Four depths below the hub [PLACEHOLDER]. The lift at depth 3 also opens depth 4.
const MAX_DEPTH: int = 4
## The deep depth, and the lab gate (data/skills.json `lab_gates`, level 35) that shuts the hatch
## down to it.
const DEEP_DEPTH: int = 2
const DEEP_GATE: String = "ice_caves_cores"
## The hub's way down, the heater crate and the notice board (all floor in the hub's map).
const HATCH_CELL := Vector2i(8, 16)
const CRATE_CELL := Vector2i(12, 18)
const SIGN_CELL := Vector2i(8, 18)
## The terraform test pod, in the west corner of the hub's big room, clear of the finds, the camp
## and the notice board (feat/test-pod) [PLACEHOLDER].
const POD_CELL := Vector2i(5, 12)
## What inspecting the sealed pod shows [PLACEHOLDER].
const POD_LINE: String = "A sealed terraform trial pod, still warm and wet inside. A panel says one opening a day."
## Cold gained per game hour, in percent [PLACEHOLDER]; a full day is 24 hours.
const COLD_PER_HOUR: float = 10.0
## Past this much cold the instruments drift [PLACEHOLDER].
const COLD_THRESHOLD: float = 50.0
const COLD_MAX: float = 100.0
## Steering and tire wear multiplier on a rover driven in the caves past the threshold [PLACEHOLDER].
const DRIFT_MULTIPLIER: float = 1.5
## A heater cartridge costs this many credits [PLACEHOLDER]; it resets the cold.
const HEATER_COST_CREDITS: int = 40
## Below this much cold the crate won't sell a heater, in percent [PLACEHOLDER].
const HEATER_MIN_COLD: float = 10.0
## Back in the caves within this many game hours of leaving keeps the old cold [PLACEHOLDER];
## later than that, the cold starts again from 0.
const COLD_GRACE_HOURS: float = 1.0
## The rooms (top left), as the Mine has them: west, east, north.
const ROOMS: Array[Rect2i] = [Rect2i(2, 8, 7, 5), Rect2i(15, 8, 7, 5), Rect2i(8, 1, 7, 5)]
const CARVES: Array[Rect2i] = [Rect2i(8, 15, 7, 4), Rect2i(10, 13, 3, 8), Rect2i(11, 6, 2, 8)]
const LANDING := Rect2i(8, 15, 7, 4)
const PER_ROOM: int = 2
const ON_LANDING: int = 1
## What a find is, by kind, and what it pays [PLACEHOLDER].
const KINDS: Array[String] = ["core", "core", "mineral", "mineral", "probe"]
const REWARDS: Dictionary = {
	"core": { "credits": 10 },
	"mineral": { "crystal_ore": 1, "credits": 6 },
	"probe": { "credits": 24 },
}
const NAMES: Dictionary = { "core": "an ice core", "mineral": "a mineral", "probe": "a frozen probe",
		"deep_core": "a deep ice core" }
## Depth 2 onward: the rooms sit a column nearer the edge, and the finds are mostly deep cores [PLACEHOLDER].
const DEEP_ROOMS: Array[Rect2i] = [Rect2i(1, 9, 7, 5), Rect2i(16, 9, 7, 5), Rect2i(9, 2, 6, 5)]
const DEEP_KINDS: Array[String] = ["deep_core", "deep_core", "deep_core", "mineral", "probe"]
## What a deep core pays when the pack can't hold another (a deep core is worth keeping for the
## lab; see GameState) and what depth 2's other finds pay [PLACEHOLDER].
const DEEP_REWARDS: Dictionary = {
	"deep_core": { "credits": 30 },
	"mineral": { "crystal_ore": 2, "credits": 12 },
	"probe": { "credits": 48 },
}

## Reward growth per level below the first deep cavern [PLACEHOLDER].
const DEEP_CREDIT_RATE: float = 0.25
const DEEP_ORE_PER_LEVEL: int = 1


# --- The hub --------------------------------------------------------------------

static var _hub: PackedStringArray


## The ramp approach, landing and open ice hall [PLACEHOLDER].
static func hub_grid() -> PackedStringArray:
	if _hub.is_empty():
		var cells: Array = _blank_cells()
		for area: Rect2i in [Rect2i(10, 18, 3, 3), Rect2i(6, 16, 10, 3),
				Rect2i(4, 11, 15, 6), Rect2i(7, 10, 10, 2)]:
			_carve(cells, area)
		for block: Vector2i in [Vector2i(7, 12), Vector2i(15, 14), Vector2i(17, 15)]:
			cells[block.y][block.x] = "#"
		_hub = _join(cells)
	return _hub

static func hatch_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), HATCH_CELL)


static func crate_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), CRATE_CELL)


static func sign_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), SIGN_CELL)


static func pod_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), POD_CELL)


static func near_pod(at: Vector3) -> bool:
	return _near(pod_position(), at)


static func near_hatch(at: Vector3) -> bool:
	return _near(hatch_position(), at)


static func near_crate(at: Vector3) -> bool:
	return _near(crate_position(), at)


static func near_sign(at: Vector3) -> bool:
	return _near(sign_position(), at)


static func _near(there: Vector3, at: Vector3) -> bool:
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


# --- Depths ---------------------------------------------------------------------

## Depth `depth` on `day`: { "depth", "day", "grid", "start", "rooms", "finds" (Array of
## { "id", "kind", "cell", "room" }) }. "room" is -1 for the landing. Depths 1 to MAX_DEPTH
## exist: any other asks for {}. The same seed and day give the same layout.
static func layout(world_seed: int, depth: int, day: int) -> Dictionary:
	if depth < 1 or depth > MAX_DEPTH:
		return {}
	if depth >= DEEP_DEPTH:
		var planned: Dictionary = planned_floor(IcePlans.plan_for(world_seed, depth, day), world_seed, depth, day)
		if not planned.is_empty():
			return planned
	return old_layout(world_seed, depth, day)


## `plan` (IcePlans) as depth `depth` on `day`, the layout with "plan" (its id) added, or {} when
## the plan fails its check: every find placed, and the start, way up, hatch, lift, landing, chamber
## middles and finds all on floor that joins up.
static func planned_floor(plan: Dictionary, world_seed: int, depth: int, day: int) -> Dictionary:
	var base: int = ZoneDepth.stream(world_seed, ZONE, depth, day)
	var drawn: Dictionary = MinePlans.build(plan, base, depth)
	var grid: PackedStringArray = drawn["grid"]
	var rooms: Array[Rect2i] = drawn["rooms"]
	var used: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL,
			ZoneDepth.HATCH_CELL + Vector2i(0, 1), ZoneDepth.LIFT_CELL, ZoneDepth.LIFT_CELL + Vector2i(0, 1)]
	var finds: Array = _finds(base, grid, rooms, used, depth)
	if finds.size() != find_count():
		return {}
	var need: Array[Vector2i] = used.duplicate()
	need.append(LANDING.get_center())
	for room: Rect2i in rooms:
		need.append(room.get_center())
	for find: Dictionary in finds:
		need.append(find["cell"])
	if not MinePlans.joined(grid, need):
		return {}
	return { "depth": depth, "day": day, "grid": grid, "start": ZoneDepth.START_CELL, "rooms": rooms,
			"finds": finds, "plan": drawn["plan"] }


## The floor from before the plans: depth 1 as it always was, and below it the hash-carved caverns
## (or the plain rooms when a cavern fails its check). Depths 2 to 4 only fall back to this.
static func old_layout(world_seed: int, depth: int, day: int) -> Dictionary:
	if depth < 1 or depth > MAX_DEPTH:
		return {}
	var deep: bool = depth >= DEEP_DEPTH
	var base: int = ZoneDepth.stream(world_seed, ZONE, depth, day)
	var cells: Array = _blank_cells()
	var room_set: Array[Rect2i] = DEEP_ROOMS if deep else ROOMS
	for room: Rect2i in room_set:
		_carve(cells, room)
	for area: Rect2i in CARVES:
		_carve(cells, area)
	# The passages join the west and east rooms to the trunk; the hash moves each a row.
	var west_y: int = 9 + ZoneDepth.draw(base, 30, 2)
	var east_y: int = 9 + ZoneDepth.draw(base, 31, 2)
	# The deep fallback passages run from the room edges, so each is a longer walk.
	if deep:
		_carve(cells, Rect2i(7, west_y, 6, 2))
		_carve(cells, Rect2i(11, east_y, 6, 2))
	else:
		_carve(cells, Rect2i(8, west_y, 5, 2))
		_carve(cells, Rect2i(11, east_y, 5, 2))
	var grid: PackedStringArray = _join(cells)
	var rooms: Array[Rect2i] = room_set.duplicate()
	var used: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL]
	# Keep the trunk hatch clear, with the original reservation on the first two floors.
	if ZoneDepth.is_lift_depth(depth, ZONE):
		used.append_array(ZoneDepth._kept_clear(depth))
	elif has_way_down(depth):
		used.append(ZoneDepth.HATCH_CELL)
	var finds: Array = []
	if deep:
		var cavern_cells: Array = _blank_cells()
		_carve_caverns(cavern_cells, base)
		var caverns: PackedStringArray = _join(cavern_cells)
		var cavern_finds: Array = _finds(base, caverns, rooms, used, depth)
		var required_floor: Array[Vector2i] = used.duplicate()
		if depth == DEEP_DEPTH:
			# Accept the original cavern and finds even if a column covers the new hatch.
			required_floor.erase(ZoneDepth.HATCH_CELL)
		if _caverns_connected(caverns, required_floor, cavern_finds):
			grid = caverns
			finds = cavern_finds
	if finds.is_empty():
		finds = _finds(base, grid, rooms, used, depth)
	if depth == DEEP_DEPTH:
		var hatch: Vector2i = ZoneDepth.HATCH_CELL
		var row: String = grid[hatch.y]
		if row[hatch.x] == "#":
			grid[hatch.y] = row.substr(0, hatch.x) + "." + row.substr(hatch.x + 1)
	return { "depth": depth, "day": day, "grid": grid, "start": ZoneDepth.START_CELL, "rooms": rooms,
			"finds": finds }


## Broad overlapping caverns with a handful of single-cell rock columns [PLACEHOLDER].
static func _carve_caverns(cells: Array, base: int) -> void:
	for room: Rect2i in DEEP_ROOMS:
		_carve(cells, room)
	for area: Rect2i in CARVES:
		_carve(cells, area)
	_carve(cells, Rect2i(6, 5, 12, 10))
	var west_y: int = 6 + ZoneDepth.draw(base, 30, 3)
	var west_h: int = 6 + ZoneDepth.draw(base, 32, 2)
	_carve(cells, Rect2i(2, west_y, 7, west_h))
	var east_y: int = 6 + ZoneDepth.draw(base, 31, 3)
	var east_h: int = 6 + ZoneDepth.draw(base, 33, 2)
	_carve(cells, Rect2i(15, east_y, 7, east_h))
	var north_x: int = 6 + ZoneDepth.draw(base, 34, 4)
	var north_w: int = 9 + ZoneDepth.draw(base, 35, 3)
	_carve(cells, Rect2i(north_x, 2, north_w, 5))
	var south_x: int = 5 + ZoneDepth.draw(base, 36, 3)
	_carve(cells, Rect2i(south_x, 14, 12, 4))
	# The landing contains the lift and its approach, and stays floor in both carves.
	var keep_floor: Array[Vector2i] = []
	for room: Rect2i in DEEP_ROOMS:
		keep_floor.append(room.get_center())
	keep_floor.append(ZoneDepth.START_CELL)
	keep_floor.append(ZoneDepth.UP_CELL)
	for ly: int in range(LANDING.position.y, LANDING.end.y):
		for lx: int in range(LANDING.position.x, LANDING.end.x):
			keep_floor.append(Vector2i(lx, ly))
	var pre_grid: PackedStringArray = _join(cells)
	var options: Array[Vector2i] = ZoneDepth._floor_cells(pre_grid, Rect2i(3, 3, 18, 12))
	var placed: Array[Vector2i] = []
	var columns: int = 4 + ZoneDepth.draw(base, 40, 3)
	for i: int in columns:
		var open_cells: Array[Vector2i] = []
		for cell: Vector2i in options:
			if cell in keep_floor:
				continue
			var clear: bool = true
			for other: Vector2i in placed:
				if absi(cell.x - other.x) <= 1 and absi(cell.y - other.y) <= 1:
					clear = false
					break
			if clear:
				open_cells.append(cell)
		if open_cells.is_empty():
			break
		var pick: Vector2i = open_cells[ZoneDepth.draw(base, 41 + i, open_cells.size())]
		placed.append(pick)
		cells[pick.y][pick.x] = "#"


## Check the cavern floor plan from START_CELL before using it.
static func _caverns_connected(grid: PackedStringArray, kept: Array[Vector2i], finds: Array) -> bool:
	if finds.size() != find_count():
		return false
	var bounds := Rect2i(0, 0, ZoneDepth.WIDTH, ZoneDepth.HEIGHT)
	if grid[ZoneDepth.START_CELL.y][ZoneDepth.START_CELL.x] != ".":
		return false
	var queue: Array[Vector2i] = [ZoneDepth.START_CELL]
	var seen: Dictionary = {ZoneDepth.START_CELL: true}
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if bounds.has_point(next) and not seen.has(next) and grid[next.y][next.x] == ".":
				seen[next] = true
				queue.append(next)
	var floor_count: int = 0
	for row: String in grid:
		floor_count += row.count(".")
	if seen.size() != floor_count:
		return false
	if not seen.has(LANDING.get_center()):
		return false
	for room: Rect2i in DEEP_ROOMS:
		if not seen.has(room.get_center()):
			return false
	for cell: Vector2i in kept:
		if not seen.has(cell):
			return false
	for find: Dictionary in finds:
		if not seen.has(find["cell"]):
			return false
	return true


## The finds: PER_ROOM in each room and ON_LANDING on the landing, never on the start or the
## way up. Ids are "d<depth>_f<number>" in this order; "room" is the room's number, or -1 on the landing.
static func _finds(base: int, grid: PackedStringArray, rooms: Array[Rect2i], used_in: Array[Vector2i], depth: int = 1) -> Array:
	var kinds: Array[String] = DEEP_KINDS if depth >= DEEP_DEPTH else KINDS
	var finds: Array = []
	var used: Array[Vector2i] = used_in.duplicate()
	var places: Array = []
	for index: int in rooms.size():
		places.append([rooms[index], PER_ROOM, index])
	places.append([LANDING, ON_LANDING, -1])
	for area: Array in places:
		var options: Array[Vector2i] = ZoneDepth._floor_cells(grid, area[0])
		for pick: int in int(area[1]):
			var free: Array[Vector2i] = []
			for option: Vector2i in options:
				if not option in used:
					free.append(option)
			if free.is_empty():
				break
			free = ZoneDepth.outer_ring(free, depth)
			var index: int = finds.size()
			var cell: Vector2i = free[ZoneDepth.draw(base, 100 + index, free.size())]
			used.append(cell)
			finds.append({ "id": ZoneDepth.find_id(index, depth), "kind": kinds[ZoneDepth.draw(base, 200 + index, kinds.size())],
					"cell": cell, "room": int(area[2]) })
	return finds


static func find_count() -> int:
	return PER_ROOM * ROOMS.size() + ON_LANDING


## What a find pays: { "crystal_ore": n, "credits": n }, only what it has.
static func reward(kind: String, depth: int = 1) -> Dictionary:
	var table: Dictionary = DEEP_REWARDS if depth >= DEEP_DEPTH else REWARDS
	var pay: Dictionary = (table.get(kind, REWARDS.get(kind, {})) as Dictionary).duplicate()
	var levels: int = maxi(depth - DEEP_DEPTH, 0)
	if pay.has("credits"):
		pay["credits"] = roundi(int(pay["credits"]) * (1.0 + DEEP_CREDIT_RATE * levels))
	if pay.has("crystal_ore"):
		pay["crystal_ore"] = int(pay["crystal_ore"]) + DEEP_ORE_PER_LEVEL * levels
	return pay


## Whether this floor has a hatch down.
static func has_way_down(depth: int) -> bool:
	return depth < MAX_DEPTH


static func reward_text(kind: String, depth: int = 1) -> String:
	var parts: PackedStringArray = []
	var pay: Dictionary = reward(kind, depth)
	if pay.has("crystal_ore"):
		parts.append("%d crystal ore" % int(pay["crystal_ore"]))
	if pay.has("credits"):
		parts.append("%s CR" % SP811.integer(int(pay["credits"])))
	return "Took %s: %s." % [NAMES.get(kind, kind), " and ".join(parts)]


# --- The cold -------------------------------------------------------------------

## The cold, 0 to 100 %, of a player who came into the caves at game-day stamp `since`, at
## game-day stamp `now`. Pure; a stamp in the future is no cold.
static func cold(since: float, now: float) -> float:
	return clampf((now - since) * 24.0 * COLD_PER_HOUR, 0.0, COLD_MAX)


static func is_drifting(cold_percent: float) -> bool:
	return cold_percent >= COLD_THRESHOLD


## What cold does to the wear on a rover's steering encoder and tire gauges: nothing under the
## threshold, DRIFT_MULTIPLIER past it.
static func drift_multiplier(cold_percent: float) -> float:
	return DRIFT_MULTIPLIER if is_drifting(cold_percent) else 1.0


## The HUD line for a cold reading.
static func cold_text(cold_percent: float) -> String:
	if is_drifting(cold_percent):
		return ZoneDepth.danger_line("COLD", cold_percent, "pack's warmth") + " The instruments drift. Steering and tires wear %.1f× as fast. A heater cartridge resets it." % DRIFT_MULTIPLIER
	return ZoneDepth.danger_line("COLD", cold_percent, "pack's warmth")


## Why a farm can't buy a heater cartridge, or "". Pure: GameState passes what it has.
static func heater_problem(place: String, depth: int, credits: int, near_crate_now: bool, cold_now: float = COLD_MAX) -> String:
	if place != ZONE or depth != 0:
		return "Heater cartridges are sold at the crate in the Ice Caves' hub."
	if not near_crate_now:
		return "The rover is too far from the crate."
	if credits < HEATER_COST_CREDITS:
		return "A heater cartridge costs %d CR." % HEATER_COST_CREDITS
	if cold_now < HEATER_MIN_COLD:
		return "You're not cold enough for a heater cartridge yet."
	return ""


## Whether a player who left the caves at `left` and is back at `now` keeps their old cold.
static func within_grace(left: float, now: float) -> bool:
	return now >= left and (now - left) * 24.0 <= COLD_GRACE_HOURS


## Why a saved `cold_since` can't be, or "". Shape only: a player id to a finite stamp.
static func cold_problem(stamps: Variant) -> String:
	if not stamps is Dictionary:
		return "'cold_since' is not a dictionary."
	for who: Variant in stamps:
		var stamp: Variant = stamps[who]
		if not who is String or not (stamp is float or stamp is int) or not is_finite(float(stamp)) or float(stamp) < 0.0:
			return "'cold_since' has an entry that is not a player and a day."
	return ""


# --- Cells ----------------------------------------------------------------------

static func _blank_cells() -> Array:
	var cells: Array = []
	for y: int in ZoneDepth.HEIGHT:
		var row: Array = []
		row.resize(ZoneDepth.WIDTH)
		row.fill("#")
		cells.append(row)
	return cells


static func _carve(cells: Array, area: Rect2i) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if y >= 0 and y < ZoneDepth.HEIGHT and x >= 0 and x < ZoneDepth.WIDTH:
				cells[y][x] = "."


static func _join(cells: Array) -> PackedStringArray:
	var grid := PackedStringArray()
	for row: Array in cells:
		grid.append("".join(row))
	return grid
