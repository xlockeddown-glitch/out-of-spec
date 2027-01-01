class_name VallesDepth
extends RefCounted
## Valles Marineris, the first far site (docs/design/zones.md section 11, build slices 30 and 122): the
## canyon hub, four depths further down the canyon, and the three hazards: wind, thin air and the
## long drive. Laid out from the same integer hash as the other zones (ZoneDepth.stream) on the
## same 24 by 22 grid of 3 m cells, so the tunnels scene, the rover's hold and the host's checks
## work unchanged. Pure rules and words; the props are the scene's, the air stamps are GameState's
## (`cold_since`, saved and synced: the same stamp the Ice Caves' cold uses, read here as air).
## Every number and name here is a [PLACEHOLDER].
##
## Wind: each hour of each depth is gusting or not, a pure function of the seed, the depth and the
## game hour. While it gusts, a rover on open floor drives slower; floor beside a wall (the talus
## at the canyon's foot) is shelter. Thin air: the suit's air drains THIN_AIR_MULT times as fast
## as the base rate; at 100 % the host takes no more finds until the player has been out for
## longer than the grace. The long drive: the first trip costs FIRST_DRIVE_HOURS of game time;
## fast travel after the first visit costs none.

const ZONE: String = "valles_marineris"
## Four depths below the hub [PLACEHOLDER]; travel is by the descent (no lift at depth 3 [ASSUMPTION]).
const MAX_DEPTH: int = 4
## A lab gate on the hatch from depth 2 [ASSUMPTION].
const DEEP_DEPTH: int = 3
const DEEP_GATE: String = "valles_deep"
## The hub's way down is the Lava hub's (ZoneDepth.DESCENT_CELL), so the same rover checks work.
const NAMES: Dictionary = { "sediment": "a layered core", "mineral": "a mineral" }

## The wall bands a layered core is cut from, bottom to top (the scene stacks the same bands).
const BAND_NAMES: Array[String] = ["red clay", "pale ash", "rust shale", "grey silt", "ochre sand", "white salt"]

## What a find pays [PLACEHOLDER].
const REWARDS: Dictionary = {
	"sediment": { "credits": 14 },
	"mineral": { "crystal_ore": 1, "credits": 8 },
}
## Growth per level from DEEP_DEPTH up; depths 1 and 2 pay the base [PLACEHOLDER].
const CREDIT_RATE: float = 0.25
const ORE_PER_LEVEL: int = 1
const KINDS: Array[String] = ["sediment", "sediment", "sediment", "mineral"]

## The rooms and passages of each depth (top left): three rooms and the trunk, as the Ice Caves have.
const ROOMS: Dictionary = {
	1: [Rect2i(2, 8, 7, 5), Rect2i(15, 8, 7, 5), Rect2i(8, 1, 7, 5)],
	2: [Rect2i(1, 7, 8, 7), Rect2i(14, 9, 8, 5), Rect2i(9, 1, 6, 6)],
	# Depths 3 and 4 [PLACEHOLDER]: wider/shifted rooms on the same trunk and passages.
	3: [Rect2i(1, 6, 8, 7), Rect2i(14, 7, 9, 7), Rect2i(7, 1, 10, 5)],
	4: [Rect2i(1, 7, 9, 7), Rect2i(15, 6, 8, 8), Rect2i(6, 1, 12, 5)],
}
const CARVES: Array[Rect2i] = [Rect2i(8, 15, 7, 4), Rect2i(10, 13, 3, 8), Rect2i(11, 6, 2, 8)]
const LANDING := Rect2i(8, 15, 7, 4)
const PER_ROOM: int = 2
const ON_LANDING: int = 1

## The hub: a canyon floor between two walls (a plan's "top" to "bottom" rows are floor); the
## rock above and below is the walls, and the floor's first and last rows (and its end columns)
## are the talus at the walls' feet.
## Slice 301: the hub has three outlines, picked by the world seed (ZoneDepth.hub_variant), the same
## for host and guest. Each is a canyon floor of its own rows and columns; the stem runs from the
## floor's bottom row to the landing, which never moves (the rover's exit pad is below it). The
## hatch and the notice board stand on the floor, off the stem and off the first and last rows
## (the posts either side of the hatch and the talus need rows to spare). The walls and the talus
## follow the floor's rows and columns (VallesHub). Every number here is a [PLACEHOLDER].
##  0: the original wide canyon, the way down in the landing's west end.
##  1: a narrow canyon in the north, running east to the rim, the way down at its east end.
##  2: a canyon in the south that stops short of the east, the way down at its west end.
const HUB_PLANS: Array[Dictionary] = [
	{ "top": 5, "bottom": 11, "left": 1, "right": 22, "hatch": Vector2i(8, 16), "sign": Vector2i(3, 8), "picnic": Vector2i(18, 8) },
	{ "top": 2, "bottom": 8, "left": 5, "right": 22, "hatch": Vector2i(18, 5), "sign": Vector2i(7, 4), "picnic": Vector2i(12, 5) },
	{ "top": 8, "bottom": 13, "left": 1, "right": 17, "hatch": Vector2i(3, 10), "sign": Vector2i(15, 10), "picnic": Vector2i(9, 11) },
]

## Wind [PLACEHOLDER]: this share of hours gusts; on open floor a gust slows the rover to this fraction of its speed (30 % slower).
const GUST_PERCENT: int = 35
const GUST_FACTOR: float = 0.7

## Thin air [PLACEHOLDER]: percent of a suit's air used per game hour at the base rate, times THIN_AIR_MULT.
const AIR_PER_HOUR_BASE: float = 8.0
const THIN_AIR_MULT: float = 1.5
const AIR_WARN: float = 75.0
const AIR_MAX: float = 100.0
## Back within this many game hours of leaving keeps the air used so far [PLACEHOLDER].
const AIR_GRACE_HOURS: float = 1.0

## The long drive [PLACEHOLDER]: game hours the first trip takes on top of the usual.
const FIRST_DRIVE_HOURS: float = 2.0

## The quest "Layer by Layer": distinct wall bands per set [PLACEHOLDER 3]; the per-player counters.
const QUEST_BANDS: int = 3
## The quest this zone has (data/quests.json).
const QUEST_ID: String = "layer_by_layer"
const BAND_MASK: String = "valles_bands"
const NEW_BAND: String = "valles_new_band"

## The hub maps already built, by outline (the world seed may change between tests).
static var _hubs: Dictionary = {}


# --- The hub --------------------------------------------------------------------

## The outline `world_seed` gets: one of HUB_PLANS.
static func plan_for(world_seed: int) -> Dictionary:
	return HUB_PLANS[ZoneDepth.hub_variant(ZONE, world_seed)]


## The outline of the running world.
static func plan() -> Dictionary:
	return plan_for(GameState.world_seed)


## The middle of the open corner for the picnic spot, a station project.
static func picnic_at() -> Vector2:
	var at: Vector3 = TunnelRock.at_in(hub_grid(), plan()["picnic"])
	return Vector2(at.x, at.z)


## The hub's map: the canyon floor, and the Lava hub's landing and stem below it so the way up
## and the start are the same cells.
static func hub_grid() -> PackedStringArray:
	return hub_grid_for(GameState.world_seed)


static func hub_grid_for(world_seed: int) -> PackedStringArray:
	var variant: int = ZoneDepth.hub_variant(ZONE, world_seed)
	if not _hubs.has(variant):
		var spec: Dictionary = HUB_PLANS[variant]
		var cells: Array = _blank_cells()
		var left: int = spec["left"]
		var top: int = spec["top"]
		_carve(cells, Rect2i(left, top, int(spec["right"]) - left + 1, int(spec["bottom"]) - top + 1))
		_carve(cells, Rect2i(10, int(spec["bottom"]), 3, 21 - int(spec["bottom"])))
		_carve(cells, LANDING)
		_hubs[variant] = _join(cells)
	return _hubs[variant]


static func hatch_position() -> Vector3:
	return ZoneDepth.descent_position(0, ZONE)


static func near_hatch(at: Vector3) -> bool:
	return ZoneDepth.near_descent(at, 0, ZONE)


## The notice board's cell on the floor (the outline's own).
static func sign_cell() -> Vector2i:
	return plan()["sign"]


static func sign_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), sign_cell())


static func near_sign(at: Vector3) -> bool:
	var there: Vector3 = sign_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


# --- The depths -----------------------------------------------------------------

## Depth `depth` on `day`: { "depth", "day", "grid", "start", "rooms", "finds" (Array of
## { "id", "kind", "cell", "room", "band" }) }. "room" is -1 for the landing; "band" is the wall
## band a layered core is cut from (-1 for a mineral). The same seed and day give the same layout.
static func layout(world_seed: int, depth: int, day: int) -> Dictionary:
	if depth < 1 or depth > MAX_DEPTH:
		return {}
	var base: int = ZoneDepth.stream(world_seed, ZONE, depth, day)
	var cells: Array = _blank_cells()
	var rooms: Array[Rect2i] = []
	for room: Rect2i in ROOMS[depth]:
		rooms.append(room)
		_carve(cells, room)
	for area: Rect2i in CARVES:
		_carve(cells, area)
	# The passages join the west and east rooms to the trunk; the hash moves each a row.
	var west_y: int = 9 + ZoneDepth.draw(base, 30, 2)
	var east_y: int = 9 + ZoneDepth.draw(base, 31, 2)
	_carve(cells, Rect2i(8, west_y, 5, 2))
	_carve(cells, Rect2i(11, east_y, 5, 2))
	var grid: PackedStringArray = _join(cells)
	var used: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL]
	return { "depth": depth, "day": day, "grid": grid, "start": ZoneDepth.START_CELL, "rooms": rooms,
			"finds": _finds(base, depth, grid, rooms, used) }


## The finds: PER_ROOM in each room and ON_LANDING on the landing, never on the start, the way up
## or the hatch. Ids are "d<depth>_f<number>"; "room" is the room's number, or -1 on the landing.
static func _finds(base: int, depth: int, grid: PackedStringArray, rooms: Array[Rect2i], used_in: Array[Vector2i]) -> Array:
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
			var index: int = finds.size()
			var cell: Vector2i = free[ZoneDepth.draw(base, 100 + index, free.size())]
			used.append(cell)
			var kind: String = KINDS[ZoneDepth.draw(base, 200 + index, KINDS.size())]
			finds.append({ "id": ZoneDepth.find_id(index, depth), "kind": kind, "cell": cell, "room": int(area[2]),
					"band": ZoneDepth.draw(base, 300 + index, BAND_NAMES.size()) if kind == "sediment" else -1 })
	return finds


static func find_count() -> int:
	return PER_ROOM * 3 + ON_LANDING


## What a find pays: { "crystal_ore": n, "credits": n }, only what it has.
static func reward(kind: String, depth: int = 1) -> Dictionary:
	var pay: Dictionary = (REWARDS.get(kind, {}) as Dictionary).duplicate()
	var levels: int = maxi(depth - DEEP_DEPTH + 1, 0)
	if pay.has("credits"):
		pay["credits"] = roundi(int(pay["credits"]) * (1.0 + CREDIT_RATE * levels))
	if pay.has("crystal_ore"):
		pay["crystal_ore"] = int(pay["crystal_ore"]) + ORE_PER_LEVEL * levels
	return pay


static func has_way_down(depth: int) -> bool:
	return depth >= 0 and depth < MAX_DEPTH


static func reward_text(kind: String, band: int = -1, depth: int = 1) -> String:
	var parts: PackedStringArray = []
	var pay: Dictionary = reward(kind, depth)
	if pay.has("crystal_ore"):
		parts.append("%d crystal ore" % int(pay["crystal_ore"]))
	if pay.has("credits"):
		parts.append("%s CR" % SP811.integer(int(pay["credits"])))
	var what: String = NAMES.get(kind, kind)
	if kind == "sediment" and band >= 0 and band < BAND_NAMES.size():
		what = "a layered core from the %s band" % BAND_NAMES[band]
	return "Took %s: %s." % [what, " and ".join(parts)]


## True if a find with a wall band (a layered core) is `kind`.
static func is_core(kind: String) -> bool:
	return kind == "sediment"


# --- Wind -----------------------------------------------------------------------

## Whether the wind gusts on `depth` (0 is the hub) in the game hour `elapsed_days` is in. Pure.
static func gusting(world_seed: int, depth: int, elapsed_days: float) -> bool:
	var hour: int = floori(maxf(elapsed_days, 0.0) * 24.0)
	return ZoneDepth.draw(ZoneDepth.stream(world_seed, ZONE, depth, hour), 7, 100) < GUST_PERCENT


## True where a floor cell is sheltered: a wall within a cell of it (the talus at the walls' feet).
static func sheltered(grid: PackedStringArray, cell: Vector2i) -> bool:
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			if (dx != 0 or dy != 0) and _is_rock(grid, cell + Vector2i(dx, dy)):
				return true
	return false


static func _is_rock(grid: PackedStringArray, cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= grid.size() or cell.x < 0 or cell.x >= grid[cell.y].length():
		return true
	return grid[cell.y][cell.x] == "#"


## The drive factor of a rover at `cell` of `grid` at `depth`: GUST_FACTOR on open floor in a
## gust, else 1. Pure.
static func wind_factor(world_seed: int, depth: int, elapsed_days: float, grid: PackedStringArray, cell: Vector2i) -> float:
	if gusting(world_seed, depth, elapsed_days) and not sheltered(grid, cell):
		return GUST_FACTOR
	return 1.0


## The rover's hook (rover_controller): 1 off Valles, else the factor for this screen's map. `at` is
## the rover's place in metres on the floor plane.
static func wind_factor_at(at: Vector2) -> float:
	if ZoneDepth.local_zone != ZONE:
		return 1.0
	var cell := Vector2i(roundi(at.x / TunnelRock.CELL_M + (ZoneDepth.WIDTH - 1) * 0.5),
			roundi(at.y / TunnelRock.CELL_M + (ZoneDepth.HEIGHT - 1) * 0.5))
	return wind_factor(GameState.world_seed, ZoneDepth.local_depth, GameClock.elapsed_days, TunnelRock.grid(), cell)


## The phone line for the wind.
static func wind_text(is_gusting: bool, is_sheltered: bool) -> String:
	if not is_gusting:
		return "WIND: calm."
	if is_sheltered:
		return "WIND: gusting, but the talus gives shelter here."
	return "WIND: gusting. The open floor is %d %% slower; the talus at the wall feet is out of it." % roundi((1.0 - GUST_FACTOR) * 100.0)


# --- Thin air -------------------------------------------------------------------

## The suit's air used, 0 to 100 %, of a player who came in at game-day stamp `since`, at `now`.
## Drains THIN_AIR_MULT times the base rate. Pure; a stamp in the future is nothing used.
static func air_used(since: float, now: float) -> float:
	return clampf((now - since) * 24.0 * AIR_PER_HOUR_BASE * THIN_AIR_MULT, 0.0, AIR_MAX)


static func air_is_out(used: float) -> bool:
	return used >= AIR_MAX


static func air_text(used: float) -> String:
	if air_is_out(used):
		return ZoneDepth.danger_line("THIN AIR", used, "suit's air") + " Wait just over an hour at the farm before coming back."
	if used >= AIR_WARN:
		return ZoneDepth.danger_line("THIN AIR", used, "suit's air") + " It drains %.1f times as fast in here. Head back soon." % THIN_AIR_MULT
	return ZoneDepth.danger_line("THIN AIR", used, "suit's air")


static func air_out_reply() -> String:
	return "The suit is out of air. Wait just over an hour at the farm before coming back."


## Whether a player who left at `left` and is back at `now` keeps the air they had used.
static func within_grace(left: float, now: float) -> bool:
	return now >= left and (now - left) * 24.0 <= AIR_GRACE_HOURS


# --- The long drive -------------------------------------------------------------

## The game hours the trip into Valles costs on top of the usual: FIRST_DRIVE_HOURS before the
## first visit has opened it (zones_unlocked), none after: fast travel and later drives are free.
static func drive_hours(visited: bool) -> float:
	return 0.0 if visited else FIRST_DRIVE_HOURS


static func drive_too_late_text() -> String:
	return "It is too late to start the long drive down the canyon road. Try again in the morning."


static func first_drive_text() -> String:
	return "The first drive down the canyon road takes %d hours." % roundi(FIRST_DRIVE_HOURS)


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
