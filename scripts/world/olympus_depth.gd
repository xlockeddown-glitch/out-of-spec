class_name OlympusDepth
extends RefCounted
## Olympus Mons caves, the second far site (docs/design/zones.md section 11, build slice 31): a
## huge lava tube hall under a collapsed skylight, two depths further along the tube, and three
## hazards: heat, scale (getting lost) and the long climb. Laid out from the same integer hash as the
## other zones (ZoneDepth.stream) on the same 24 by 22 grid of 3 m cells, so the tunnels scene, the
## rover's hold and the host's checks work unchanged. Pure rules and words; the props are the
## scene's, the heat stamps are GameState's (`cold_since`, the exposure clock the Ice Caves' cold and
## Valles' thin air use too: ZoneExposure), the markers are `olympus_markers`. Every number and name
## here is a [PLACEHOLDER].
##
## Heat: the suit's cooling drains HEAT_PER_HOUR percent per game hour; at 100 % the host drops the
## finds taken on this trip (taking back their rewards) and takes no more finds until the player has
## been out for longer than the grace. Scale: away from the skylight the tube is dark and the halls
## look alike; a player who has left a marker on a depth gets a "back to skylight" heading on the
## field phone there, and no one else does. The long climb: the first trip costs FIRST_DRIVE_HOURS
## of game time; fast travel after the first visit costs none.

const ZONE: String = "olympus_caves"
## Two depths below the hub [PLACEHOLDER].
const MAX_DEPTH: int = 2
const NAMES: Dictionary = { "mineral": "a mineral vein sample", "ore": "a chunk of ore" }

## The vein kinds a mineral sample is cut from [PLACEHOLDER].
const VEIN_NAMES: Array[String] = ["hematite", "pyrite", "galena", "quartz", "native copper", "olivine"]

## What a find pays [PLACEHOLDER].
const REWARDS: Dictionary = {
	"mineral": { "crystal_ore": 1, "credits": 10 },
	"ore": { "crystal_ore": 2, "credits": 4 },
}
const KINDS: Array[String] = ["mineral", "mineral", "ore"]

## The halls of each depth [PLACEHOLDER]: two huge halls and the trunk, mostly empty.
const ROOMS: Dictionary = {
	1: [Rect2i(1, 3, 9, 9), Rect2i(14, 8, 9, 6)],
	2: [Rect2i(2, 8, 9, 6), Rect2i(14, 2, 8, 10)],
}
const CARVES: Array[Rect2i] = [Rect2i(8, 15, 7, 4), Rect2i(10, 13, 3, 8), Rect2i(11, 6, 2, 8)]
const LANDING := Rect2i(8, 15, 7, 4)
const PER_ROOM: int = 2
const BLOCK_FROM_DEPTH: int = 2
const BLOCKS_PER_DEPTH: int = 3
const BLOCK_SIZE: Vector2i = Vector2i(2, 2)
const BLOCK_MARGIN: int = 1
const BLOCK_TRIES: int = 8

## The hub: one huge hall (a plan's "hall"), the stem and the landing.
## Slice 301: the hall has three outlines, picked by the world seed (ZoneDepth.hub_variant), the same
## for host and guest. Each has its own hall, way down, notice board, skylight and breakdown blocks
## (cells of the hall, none on the stem's columns 10 to 12, the hatch, the board or the skylight).
## The stem and the landing below the hall never move. Every number is a [PLACEHOLDER].
##  0: the original wide hall, the way down in the landing's west end.
##  1: a hall in the west, the way down in its north-west corner.
##  2: a hall in the east, the way down at its east end.
const HUB_PLANS: Array[Dictionary] = [
	{
		"hall": Rect2i(1, 2, 22, 11), "hatch": Vector2i(8, 16), "sign": Vector2i(3, 6), "skylight": Vector2i(6, 4),
		"blocks": [
			[Vector2i(3, 10), Vector3(6.0, 4.5, 4.5)], [Vector2i(17, 4), Vector3(7.0, 5.5, 5.0)],
			[Vector2i(20, 10), Vector3(5.0, 4.0, 6.0)], [Vector2i(15, 11), Vector3(4.0, 3.0, 3.5)],
		],
	},
	{
		"hall": Rect2i(1, 3, 14, 10), "hatch": Vector2i(4, 5), "sign": Vector2i(7, 4), "skylight": Vector2i(13, 7),
		"blocks": [
			[Vector2i(3, 10), Vector3(6.0, 4.5, 4.5)], [Vector2i(13, 4), Vector3(5.0, 4.0, 4.5)],
			[Vector2i(7, 8), Vector3(4.0, 3.0, 3.5)],
		],
	},
	{
		"hall": Rect2i(9, 2, 14, 11), "hatch": Vector2i(20, 8), "sign": Vector2i(11, 5), "skylight": Vector2i(17, 4),
		"blocks": [
			[Vector2i(20, 11), Vector3(5.0, 4.0, 4.5)], [Vector2i(14, 9), Vector3(6.0, 4.5, 4.5)],
			[Vector2i(21, 4), Vector3(4.0, 3.0, 3.5)],
		],
	},
]

## Heat [PLACEHOLDER]: percent of the suit's cooling used per game hour.
const HEAT_PER_HOUR: float = 10.0
const HEAT_WARN: float = 70.0
const HEAT_MAX: float = 100.0
## Back within this many game hours of leaving keeps the heat taken so far [PLACEHOLDER].
const HEAT_GRACE_HOURS: float = 0.75

## The long climb [PLACEHOLDER]: game hours the first trip takes on top of the usual.
const FIRST_DRIVE_HOURS: float = 3.0

## The quest "Three Veins": distinct vein kinds to bring [PLACEHOLDER 3]; the per-player counters.
const QUEST_VEINS: int = 3
const QUEST_ID: String = "three_veins"
const VEIN_MASK: String = "olympus_veins"
const NEW_VEIN: String = "olympus_new_vein"

## The hub maps already built, by outline (the world seed may change between tests).
static var _hubs: Dictionary = {}


# --- The hub --------------------------------------------------------------------

## The outline `world_seed` gets: one of HUB_PLANS.
static func plan_for(world_seed: int) -> Dictionary:
	return HUB_PLANS[ZoneDepth.hub_variant(ZONE, world_seed)]


## The outline of the running world.
static func plan() -> Dictionary:
	return plan_for(GameState.world_seed)


static func hub_grid() -> PackedStringArray:
	return hub_grid_for(GameState.world_seed)


static func hub_grid_for(world_seed: int) -> PackedStringArray:
	var variant: int = ZoneDepth.hub_variant(ZONE, world_seed)
	if not _hubs.has(variant):
		var hall: Rect2i = HUB_PLANS[variant]["hall"]
		var cells: Array = _blank_cells()
		_carve(cells, hall)
		_carve(cells, Rect2i(10, hall.end.y - 1, 3, 22 - hall.end.y))
		_carve(cells, LANDING)
		_hubs[variant] = _join(cells)
	return _hubs[variant]


static func hatch_position() -> Vector3:
	return ZoneDepth.descent_position(0, ZONE)


static func near_hatch(at: Vector3) -> bool:
	return ZoneDepth.near_descent(at, 0, ZONE)


static func sign_cell() -> Vector2i:
	return plan()["sign"]


static func skylight_cell() -> Vector2i:
	return plan()["skylight"]


static func sign_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), sign_cell())


static func near_sign(at: Vector3) -> bool:
	var there: Vector3 = sign_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


static func hub_skylight_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), skylight_cell())


# --- The depths -----------------------------------------------------------------

## Depth `depth` on `day`: { "depth", "day", "grid", "start", "rooms", "skylight" (the cell a shaft
## of light falls at), "finds" (Array of { "id", "kind", "cell", "room", "vein" }) }. "vein" is the
## vein kind a mineral sample is cut from (-1 for ore). "blocks" holds solid breakdown cell rects.
## The same seed and day give the same layout.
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
	var west_y: int = 9 + ZoneDepth.draw(base, 30, 2)
	var east_y: int = 9 + ZoneDepth.draw(base, 31, 2)
	var connectors: Array[Rect2i] = [Rect2i(8, west_y, 5, 2), Rect2i(11, east_y, 5, 2)]
	for connector: Rect2i in connectors:
		_carve(cells, connector)
	var grid: PackedStringArray = _join(cells)
	var used: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL]
	var finds: Array = _finds(base, depth, grid, rooms, used)
	var skylight: Vector2i = _skylight(base, grid, rooms, finds)
	var blocks: Array[Rect2i] = []
	if depth >= BLOCK_FROM_DEPTH:
		var protected_areas: Array[Rect2i] = CARVES.duplicate()
		protected_areas.append(LANDING)
		protected_areas.append_array(connectors)
		used.append_array([ZoneDepth.LIFT_CELL, skylight])
		for find: Dictionary in finds:
			used.append(find["cell"])
		for cell: Vector2i in used:
			protected_areas.append(Rect2i(cell, Vector2i.ONE))
		blocks = _place_blocks(base, cells, rooms, protected_areas)
		grid = _join(cells)
	return { "depth": depth, "day": day, "grid": grid, "start": ZoneDepth.START_CELL, "rooms": rooms,
			"skylight": skylight, "finds": finds, "blocks": blocks }


static func _place_blocks(base: int, cells: Array, rooms: Array[Rect2i], protected_areas: Array[Rect2i]) -> Array[Rect2i]:
	var candidates: Array[Rect2i] = []
	for room: Rect2i in rooms:
		var interior: Rect2i = room.grow(-BLOCK_MARGIN)
		for y: int in range(interior.position.y, interior.end.y - BLOCK_SIZE.y + 1):
			for x: int in range(interior.position.x, interior.end.x - BLOCK_SIZE.x + 1):
				var block := Rect2i(Vector2i(x, y), BLOCK_SIZE)
				var margin: Rect2i = block.grow(BLOCK_MARGIN)
				if not protected_areas.any(func(area: Rect2i) -> bool: return margin.intersects(area)):
					candidates.append(block)
	var floor_count: int = 0
	for row: Array in cells:
		floor_count += row.count(".")
	var blocks: Array[Rect2i] = []
	for slot: int in BLOCKS_PER_DEPTH:
		for attempt: int in BLOCK_TRIES:
			if candidates.is_empty():
				return blocks
			var index: int = ZoneDepth.draw(base, 500 + slot * BLOCK_TRIES + attempt, candidates.size())
			var block: Rect2i = candidates.pop_at(index)
			_carve(cells, block, "#")
			var reached: Array[Vector2i] = ZoneDepth._flood(cells, ZoneDepth.START_CELL, [])
			var remaining: int = floor_count - block.get_area()
			if reached.size() == remaining and ZoneDepth.UP_CELL in reached:
				blocks.append(block)
				floor_count = remaining
				var margin: Rect2i = block.grow(BLOCK_MARGIN)
				candidates = candidates.filter(func(other: Rect2i) -> bool: return not margin.intersects(other))
				break
			_carve(cells, block)
	return blocks


## The cell of the skylight: a floor cell of one of the halls that holds no find.
static func _skylight(base: int, grid: PackedStringArray, rooms: Array[Rect2i], finds: Array) -> Vector2i:
	var room: Rect2i = rooms[ZoneDepth.draw(base, 400, rooms.size())]
	var taken: Array[Vector2i] = []
	for find: Dictionary in finds:
		taken.append(find["cell"])
	var free: Array[Vector2i] = []
	for option: Vector2i in ZoneDepth._floor_cells(grid, room):
		if not option in taken:
			free.append(option)
	return free[ZoneDepth.draw(base, 401, free.size())]


static func _finds(base: int, depth: int, grid: PackedStringArray, rooms: Array[Rect2i], used_in: Array[Vector2i]) -> Array:
	var finds: Array = []
	var used: Array[Vector2i] = used_in.duplicate()
	for index_room: int in rooms.size():
		var options: Array[Vector2i] = ZoneDepth._floor_cells(grid, rooms[index_room])
		for pick: int in PER_ROOM:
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
			var kind: String = KINDS[ZoneDepth.draw(base, 200 + index, KINDS.size())]
			finds.append({ "id": ZoneDepth.find_id(index, depth), "kind": kind, "cell": cell, "room": index_room,
					"vein": ZoneDepth.draw(base, 300 + index, VEIN_NAMES.size()) if kind == "mineral" else -1 })
	return finds


static func find_count() -> int:
	return PER_ROOM * 2


## What a find pays: { "crystal_ore": n, "credits": n }, only what it has.
static func reward(kind: String) -> Dictionary:
	return (REWARDS.get(kind, {}) as Dictionary).duplicate()


static func reward_text(kind: String, vein: int = -1) -> String:
	var parts: PackedStringArray = []
	var pay: Dictionary = reward(kind)
	if pay.has("crystal_ore"):
		parts.append("%d crystal ore" % int(pay["crystal_ore"]))
	if pay.has("credits"):
		parts.append("%s CR" % SP811.integer(int(pay["credits"])))
	var what: String = NAMES.get(kind, kind)
	if kind == "mineral" and vein >= 0 and vein < VEIN_NAMES.size():
		what = "a sample from a %s vein" % VEIN_NAMES[vein]
	return "Took %s: %s." % [what, " and ".join(parts)]


## True if a find with a vein kind (a mineral vein sample) is `kind`.
static func is_vein(kind: String) -> bool:
	return kind == "mineral"


# --- Heat -----------------------------------------------------------------------

## The cooling used, 0 to 100 %, of a player who came in at game-day stamp `since`, at `now`.
## Pure; a stamp in the future is nothing used.
static func heat_used(since: float, now: float) -> float:
	return clampf((now - since) * 24.0 * HEAT_PER_HOUR, 0.0, HEAT_MAX)


static func heat_is_out(used: float) -> bool:
	return used >= HEAT_MAX


static func heat_text(used: float) -> String:
	if heat_is_out(used):
		return ZoneDepth.danger_line("HEAT", used, "suit's cooling") + " Wait about an hour at the farm before coming back."
	if used >= HEAT_WARN:
		return ZoneDepth.danger_line("HEAT", used, "suit's cooling") + " The tube is hot. Head back soon."
	return ZoneDepth.danger_line("HEAT", used, "suit's cooling")


static func heat_out_reply() -> String:
	return "The suit's cooling is spent. Wait about an hour at the farm before coming back."


static func heat_overload_text(lost_count: int) -> String:
	return "HEAT OVERLOAD: suit cooling spent — lost %s from this Olympus trip." % (
		"1 find" if lost_count == 1 else "%s finds" % SP811.integer(lost_count))


## Whether a player who left at `left` and is back at `now` keeps the heat they had taken.
static func within_grace(left: float, now: float) -> bool:
	return now >= left and (now - left) * 24.0 <= HEAT_GRACE_HOURS


# --- The long climb -------------------------------------------------------------

static func drive_hours(visited: bool) -> float:
	return 0.0 if visited else FIRST_DRIVE_HOURS


static func drive_too_late_text() -> String:
	return "It is too late to start the long climb up the shield volcano. Try again in the morning."


static func first_drive_text() -> String:
	return "The first climb up the volcano's flank takes %d hours." % roundi(FIRST_DRIVE_HOURS)


# --- Markers and the way back ----------------------------------------------------

## A player's marker on a depth: key "<player>:<depth>", value [day, cell x, cell y]. One per
## player per depth, and only today's: the tube is laid out again every day.
static func marker_key(player_id: String, depth: int) -> String:
	return "%s:%d" % [player_id, depth]


static func prune_markers(markers: Dictionary, day: int) -> Dictionary:
	var kept: Dictionary = {}
	for key: Variant in markers:
		var entry: Variant = markers[key]
		if entry is Array and (entry as Array).size() == 3 and int((entry as Array)[0]) == day:
			kept[key] = (entry as Array).duplicate()
	return kept


static func has_marker(markers: Dictionary, player_id: String, depth: int, day: int) -> bool:
	var entry: Variant = markers.get(marker_key(player_id, depth))
	return entry is Array and (entry as Array).size() == 3 and int((entry as Array)[0]) == day


static func with_marker(markers: Dictionary, player_id: String, depth: int, day: int, cell: Vector2i) -> Dictionary:
	var next: Dictionary = prune_markers(markers, day)
	next[marker_key(player_id, depth)] = [day, cell.x, cell.y]
	return next


## "" if `markers` could be a saved set, else why not.
static func markers_problem(markers: Variant) -> String:
	if not markers is Dictionary:
		return "'olympus_markers' must be a dictionary."
	for key: Variant in markers:
		var entry: Variant = (markers as Dictionary)[key]
		if not key is String or not ":" in (key as String) or not entry is Array or (entry as Array).size() != 3:
			return "'olympus_markers' has an entry that is not a player's marker."
		for part: Variant in entry:
			if not part is int and not part is float:
				return "'olympus_markers' has a marker that is not numbers."
		if int((entry as Array)[0]) < 0:
			return "'olympus_markers' has a marker from before day 0."
	return ""


static func marker_reply(depth: int) -> String:
	return "Marker left on depth %d. The phone will point you back to the skylight here." % depth


static func marker_refused_reply() -> String:
	return "You already left a marker on this depth today."


## The eight points of the compass; north is up the screen (towards -z).
const COMPASS: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]


## The phone's line: which way and how far the skylight is from `from`, in metres on the floor.
static func heading_text(from: Vector3, to: Vector3) -> String:
	var dx: float = to.x - from.x
	var dz: float = to.z - from.z
	var metres: int = roundi(Vector2(dx, dz).length())
	if metres <= 3:
		return "BACK TO SKYLIGHT: you are under it."
	var angle: float = fposmod(rad_to_deg(atan2(dx, -dz)), 360.0)
	var point: int = int(roundf(angle / 45.0)) % 8
	return "BACK TO SKYLIGHT: %s, %d m." % [COMPASS[point], metres]


# --- Cells ----------------------------------------------------------------------

static func _blank_cells() -> Array:
	var cells: Array = []
	for y: int in ZoneDepth.HEIGHT:
		var row: Array = []
		row.resize(ZoneDepth.WIDTH)
		row.fill("#")
		cells.append(row)
	return cells


static func _carve(cells: Array, area: Rect2i, tile: String = ".") -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			if y >= 0 and y < ZoneDepth.HEIGHT and x >= 0 and x < ZoneDepth.WIDTH:
				cells[y][x] = tile


static func _join(cells: Array) -> PackedStringArray:
	var grid := PackedStringArray()
	for row: Array in cells:
		grid.append("".join(row))
	return grid
