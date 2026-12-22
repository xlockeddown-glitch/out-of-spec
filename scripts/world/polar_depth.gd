class_name PolarDepth
extends RefCounted
## The Polar Caps, the third far site (docs/design/zones.md section 11, build slice 44): a hub of
## spiral troughs cut in layered ice, three depths of layered-ice halls below it, and two hazards: the
## cold and the white-out. Laid out from the same integer hash as the other zones (ZoneDepth.stream)
## on the same 24 by 22 grid of 3 m cells, so the tunnels scene, the rover's hold and the host's
## checks work unchanged. Pure rules and words; the props are the scene's, the cold stamps are
## GameState's (`cold_since`, the exposure clock the Ice Caves, Valles and Olympus use too:
## ZoneExposure). Nothing new is saved or synced. Every number and name here is a [PLACEHOLDER].
##
## Cold: the pack's warmth drains COLD_PER_HOUR percent per game hour; at 100 % the host takes no
## more finds until the player has been out for longer than the grace. It has no heater and no
## trip ledger: the cold only stops finds. White-out: on about one day in two a spell comes down
## for 90 to 180 game minutes; fog is the scene's, and finds beyond SEE_FINDS_M are not drawn. A
## pure function of the world seed and the shared clock, so every PC agrees without being told.
## The long drive: the first trip costs FIRST_DRIVE_HOURS of game time; fast travel after the
## first visit costs none. The old-climate ice cores go into the cold box the Ice Caves' cores do.
## The hatch below depth 1 opens at the lab gate.

const ZONE: String = "polar_caps"
## Three depths below the hub [PLACEHOLDER].
const MAX_DEPTH: int = 3
## A lab gate on the hatch from depth 1 [ASSUMPTION].
const DEEP_DEPTH: int = 2
const DEEP_GATE: String = "polar_caps_deep"
const NAMES: Dictionary = {
	"core": "an old-climate ice core",
	"dust": "a dust layer sample",
	"bubble": "an air-bubble sample",
}

## What a find pays [PLACEHOLDER]. A core goes in the cold box (credits only if the box is full).
const REWARDS: Dictionary = {
	"core": { "credits": 14 },
	"dust": { "crystal_ore": 1, "credits": 6 },
	"bubble": { "credits": 22 },
}
## Growth per level below depth 1 [PLACEHOLDER].
const CREDIT_RATE: float = 0.25
const ORE_PER_LEVEL: int = 1
const KINDS: Array[String] = ["core", "core", "dust", "bubble"]

## The halls of depth 1 [PLACEHOLDER]: three flat layers of ice, joined by the trunk.
const ROOMS: Array[Rect2i] = [Rect2i(1, 7, 10, 5), Rect2i(13, 7, 10, 5), Rect2i(5, 1, 14, 4)]
const CARVES: Array[Rect2i] = [Rect2i(8, 15, 7, 4), Rect2i(10, 13, 3, 8), Rect2i(11, 4, 2, 10)]
const LANDING := Rect2i(8, 15, 7, 4)
const PER_ROOM: int = 2

## The hub's spiral troughs, two cells wide, from the stem out to the end and in to the centre.
const PLAN0_TROUGHS: Array[Rect2i] = [
	Rect2i(1, 11, 20, 2), Rect2i(1, 1, 2, 12), Rect2i(1, 1, 22, 2), Rect2i(21, 1, 2, 8),
	Rect2i(5, 7, 18, 2), Rect2i(5, 4, 2, 5), Rect2i(5, 4, 13, 2), Rect2i(16, 4, 2, 2),
]
## The notice board by the stem, and the core rack at the spiral's centre [PLACEHOLDER].
const PLAN0_SIGN_CELL := Vector2i(14, 11)
const PLAN0_CENTRE_CELL := Vector2i(17, 5)

## Slice 301: the hub has three outlines, picked by the world seed (ZoneDepth.hub_variant), the same
## for host and guest. Each has its own troughs, way down, notice board, core rack (centre), ice
## spires ([cell, height in metres]) and ice layers ([cell, footprint, height]), all on the floor
## and off the stem (columns 10 to 12) and each other. The stem and the landing below never move.
## Every number is a [PLACEHOLDER].
##  0: the original spiral, the way down in the landing's west end.
##  1: the spiral turned the other way round, the way down in its west-to-east arm's far end.
##  2: an S of long troughs, the way down in the south-east bend.
const HUB_PLANS: Array[Dictionary] = [
	{
		"troughs": PLAN0_TROUGHS, "hatch": Vector2i(8, 16), "sign": PLAN0_SIGN_CELL, "centre": PLAN0_CENTRE_CELL,
		"spires": [
			[Vector2i(2, 2), 3.4], [Vector2i(20, 2), 3.0], [Vector2i(6, 5), 2.6], [Vector2i(21, 8), 3.2],
			[Vector2i(6, 8), 2.8], [Vector2i(2, 11), 3.6], [Vector2i(19, 11), 2.4],
		],
		"layers": [[Vector2i(14, 4), Vector2(2.0, 2.0), 2.2], [Vector2i(12, 8), Vector2(2.6, 2.0), 1.8]],
	},
	{
		"troughs": [
			Rect2i(3, 11, 20, 2), Rect2i(21, 1, 2, 12), Rect2i(1, 1, 22, 2), Rect2i(1, 1, 2, 8),
			Rect2i(1, 7, 18, 2), Rect2i(17, 4, 2, 5), Rect2i(6, 4, 13, 2), Rect2i(6, 4, 2, 2),
		],
		"hatch": Vector2i(21, 6), "sign": Vector2i(9, 11), "centre": Vector2i(6, 5),
		"spires": [
			[Vector2i(21, 2), 3.4], [Vector2i(3, 2), 3.0], [Vector2i(17, 5), 2.6], [Vector2i(2, 8), 3.2],
			[Vector2i(17, 8), 2.8], [Vector2i(21, 11), 3.6], [Vector2i(4, 11), 2.4],
		],
		"layers": [[Vector2i(9, 4), Vector2(2.0, 2.0), 2.2], [Vector2i(11, 8), Vector2(2.6, 2.0), 1.8]],
	},
	{
		"troughs": [
			Rect2i(1, 11, 22, 2), Rect2i(21, 5, 2, 8), Rect2i(3, 5, 20, 2), Rect2i(3, 1, 2, 6), Rect2i(3, 1, 16, 2),
		],
		"hatch": Vector2i(21, 8), "sign": Vector2i(14, 11), "centre": Vector2i(17, 2),
		"spires": [
			[Vector2i(2, 11), 3.6], [Vector2i(19, 12), 2.4], [Vector2i(22, 5), 3.2], [Vector2i(8, 6), 2.8],
			[Vector2i(15, 5), 2.6], [Vector2i(7, 2), 3.0], [Vector2i(12, 1), 3.4],
		],
		"layers": [[Vector2i(5, 12), Vector2(2.0, 2.0), 2.2], [Vector2i(7, 11), Vector2(2.6, 2.0), 1.8]],
	},
]

## Cold [PLACEHOLDER]: percent of the pack's warmth used per game hour.
const COLD_PER_HOUR: float = 12.0
const COLD_WARN: float = 70.0
const COLD_MAX: float = 100.0
## Back within this many game hours of leaving keeps the cold taken so far [PLACEHOLDER].
const COLD_GRACE_HOURS: float = 0.75

## The long drive [PLACEHOLDER]: game hours the first trip takes on top of the usual.
const FIRST_DRIVE_HOURS: float = 4.0

## White-out [PLACEHOLDER]. Tags of the hash questions (the layout uses 30, 31, 100+ and 200+).
const TAG_SPELL_DAY: int = 600
const TAG_SPELL_START: int = 601
const TAG_SPELL_LENGTH: int = 602
## One day in this many has a white-out.
const SPELL_ONE_IN: int = 2
## A spell starts this many minutes after 06:00 at the earliest, and at most SPELL_START_SPREAD more.
const SPELL_START_MIN: int = 60
const SPELL_START_SPREAD: int = 541
const SPELL_LENGTH_MIN: int = 90
const SPELL_LENGTH_SPREAD: int = 91
## Finds farther than this from the rover are not shown in a white-out, in metres.
const SEE_FINDS_M: float = 6.0
## The fog in a white-out [PLACEHOLDER]: how opaque it gets at its thickest, and the metres over
## which it builds up to that. It starts just in front of the rover, not at the lens 40 m away.
const FOG_DENSITY: float = 0.6
const FOG_SPAN_M: float = 20.0

const WORDS: Dictionary = {
	"in": "WHITE-OUT: the snow comes down and the ice goes flat. Finds are hard to see; the hatch and the way out are not.",
	"out": "The white-out has lifted.",
}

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
		var cells: Array = _blank_cells()
		for trough: Rect2i in HUB_PLANS[variant]["troughs"]:
			_carve(cells, trough)
		_carve(cells, Rect2i(10, 12, 3, 9))
		_carve(cells, LANDING)
		_hubs[variant] = _join(cells)
	return _hubs[variant]


static func hatch_position() -> Vector3:
	return ZoneDepth.descent_position(0, ZONE)


static func near_hatch(at: Vector3) -> bool:
	return ZoneDepth.near_descent(at, 0, ZONE)


static func sign_cell() -> Vector2i:
	return plan()["sign"]


static func centre_cell() -> Vector2i:
	return plan()["centre"]


static func sign_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), sign_cell())


static func near_sign(at: Vector3) -> bool:
	var there: Vector3 = sign_position()
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


static func centre_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), centre_cell())


# --- The depth ------------------------------------------------------------------

## Depth `depth` on `day`: { "depth", "day", "grid", "start", "rooms", "finds" (Array of { "id",
## "kind", "cell", "room" }) }. The same seed and day give the same layout.
static func layout(world_seed: int, depth: int, day: int) -> Dictionary:
	if depth < 1 or depth > MAX_DEPTH:
		return {}
	var base: int = ZoneDepth.stream(world_seed, ZONE, depth, day)
	var cells: Array = _blank_cells()
	var rooms: Array[Rect2i] = []
	if depth >= DEEP_DEPTH:
		rooms = _deep_rooms(base, depth)
		for room: Rect2i in rooms:
			_carve(cells, room)
		# The wide spine overlaps all three halls and reaches both the hatch and the landing.
		_carve(cells, Rect2i(8, 4, 7, 17))
		_carve(cells, LANDING)
		var deep_grid: PackedStringArray = _join(cells)
		var kept: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL,
				ZoneDepth.HATCH_CELL + Vector2i.DOWN]
		return { "depth": depth, "day": day, "grid": deep_grid, "start": ZoneDepth.START_CELL,
				"rooms": rooms, "finds": _finds(base, depth, deep_grid, rooms, kept) }
	for room: Rect2i in ROOMS:
		rooms.append(room)
		_carve(cells, room)
	for area: Rect2i in CARVES:
		_carve(cells, area)
	# A crevasse joins the north layer to each side layer, somewhere along it.
	_carve(cells, Rect2i(5 + ZoneDepth.draw(base, 30, 5), 4, 2, 4))
	_carve(cells, Rect2i(13 + ZoneDepth.draw(base, 31, 5), 4, 2, 4))
	var grid: PackedStringArray = _join(cells)
	var used: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL, ZoneDepth.HATCH_CELL]
	return { "depth": depth, "day": day, "grid": grid, "start": ZoneDepth.START_CELL, "rooms": rooms,
			"finds": _finds(base, depth, grid, rooms, used) }


## Layered halls [PLACEHOLDER]. The hash shifts the cross hall and north wall. The lower
## floor has wider side halls and a wider north hall, with no change to the spine.
static func _deep_rooms(base: int, depth: int) -> Array[Rect2i]:
	var spread: int = depth - DEEP_DEPTH
	var cross_y: int = 7 + ZoneDepth.draw(base, 30, 3)
	var north_x: int = 3 + ZoneDepth.draw(base, 31, 3) - spread
	return [
		Rect2i(north_x, 2, 14 + 2 * spread, cross_y - 1),
		Rect2i(1, cross_y, 10 + spread, 6 + spread),
		Rect2i(13 - spread, cross_y, 10 + spread, 6 + spread),
	]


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
			finds.append({ "id": ZoneDepth.find_id(index, depth), "kind": kind, "cell": cell, "room": index_room })
	return finds


static func find_count() -> int:
	return PER_ROOM * ROOMS.size()


## What a find pays: { "crystal_ore": n, "credits": n }, only what it has.
static func reward(kind: String, depth: int = 1) -> Dictionary:
	var pay: Dictionary = (REWARDS.get(kind, {}) as Dictionary).duplicate()
	var levels: int = maxi(depth - 1, 0)
	if pay.has("credits"):
		pay["credits"] = roundi(int(pay["credits"]) * (1.0 + CREDIT_RATE * levels))
	if pay.has("crystal_ore"):
		pay["crystal_ore"] = int(pay["crystal_ore"]) + ORE_PER_LEVEL * levels
	return pay


static func has_way_down(depth: int) -> bool:
	return depth >= 0 and depth < MAX_DEPTH


static func reward_text(kind: String, depth: int = 1) -> String:
	var parts: PackedStringArray = []
	var pay: Dictionary = reward(kind, depth)
	if pay.has("crystal_ore"):
		parts.append("%d crystal ore" % int(pay["crystal_ore"]))
	if pay.has("credits"):
		parts.append("%d credits" % int(pay["credits"]))
	if kind == "core":
		return "Took %s. It goes in the cold box for OIRM (or pays %s if the box is full)." % [NAMES[kind], " and ".join(parts)]
	return "Took %s: %s." % [NAMES.get(kind, kind), " and ".join(parts)]


## True if a find of `kind` is an old-climate ice core, which the cold box holds.
static func is_core(kind: String) -> bool:
	return kind == "core"


# --- Cold -----------------------------------------------------------------------

## The warmth used, 0 to 100 %, of a player who came in at game-day stamp `since`, at `now`.
## Pure; a stamp in the future is nothing used.
static func cold_used(since: float, now: float) -> float:
	return clampf((now - since) * 24.0 * COLD_PER_HOUR, 0.0, COLD_MAX)


static func cold_is_out(used: float) -> bool:
	return used >= COLD_MAX


static func cold_text(used: float) -> String:
	if cold_is_out(used):
		return "Cold %d %%: the pack's warmth is spent. Go out to the farm and come back." % int(used)
	if used >= COLD_WARN:
		return "Cold %d %%: the ice is biting. Head back soon." % int(used)
	return "Cold %d %%." % int(used)


static func cold_out_reply() -> String:
	return "The pack's warmth is spent. Go out to the farm and come back."


## Whether a player who left at `left` and is back at `now` keeps the cold they had taken.
static func within_grace(left: float, now: float) -> bool:
	return now >= left and (now - left) * 24.0 <= COLD_GRACE_HOURS


# --- The long drive -------------------------------------------------------------

static func drive_hours(visited: bool) -> float:
	return 0.0 if visited else FIRST_DRIVE_HOURS


static func drive_too_late_text() -> String:
	return "It is too late to start the long drive to the pole. Try again in the morning."


static func first_drive_text() -> String:
	return "The first drive up to the polar cap takes %d hours." % roundi(FIRST_DRIVE_HOURS)


# --- White-out ------------------------------------------------------------------

## Today's spell: { "start", "end" } in minutes after 06:00, or {} if the day has none.
static func spell_of(world_seed: int, day: int) -> Dictionary:
	var base: int = ZoneDepth.stream(world_seed, ZONE, 0, day)
	if ZoneDepth.draw(base, TAG_SPELL_DAY, SPELL_ONE_IN) != 0:
		return {}
	var start: int = SPELL_START_MIN + ZoneDepth.draw(base, TAG_SPELL_START, SPELL_START_SPREAD)
	var length: int = SPELL_LENGTH_MIN + ZoneDepth.draw(base, TAG_SPELL_LENGTH, SPELL_LENGTH_SPREAD)
	return { "start": start, "end": start + length }


## True if a white-out is down at the clock `elapsed_days` (GameClock.elapsed_days).
static func whiteout_active(world_seed: int, elapsed_days: float) -> bool:
	var minute: int = ZoneHazards.minute_of(elapsed_days)
	var day: int = floori(float(minute) / 1440.0) + 1
	var spell: Dictionary = spell_of(world_seed, day)
	if spell.is_empty():
		return false
	var into: int = minute - (day - 1) * 1440
	return into >= int(spell["start"]) and into < int(spell["end"])


## Whether a prop is drawn `distance` metres from the rover in a white-out. Only finds fade; the
## hatch, the entry and the rest never do.
static func shown_in_whiteout(is_find: bool, distance: float) -> bool:
	return not is_find or distance <= SEE_FINDS_M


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
