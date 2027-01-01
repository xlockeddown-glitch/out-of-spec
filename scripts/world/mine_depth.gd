class_name MineDepth
extends RefCounted
## The Abandoned Colony Mine (docs/design/zones.md section 13, build step 14): its hub and
## its depths 1 to 6, laid out from the same integer hash as the other zones (ZoneDepth.stream),
## on the same 24 by 22 grid of 3 m cells so the tunnels scene, the rover's hold and the
## host's checks work unchanged. Pure rules and words; the props are the scene's, the shoring
## props and the shored rooms are GameState's (`mine_props`, `rooms_shored`, saved).
## Every number and name here is a [PLACEHOLDER].
##
## The collapse (zones doc section 5): each day the hash drops a rockfall across the way
## into one or two of the three side rooms at depths 1 to 3 (always two from depth 4, and
## all three at depth 6). A find in a blocked room cannot be taken that day, whatever the
## rover does. Shoring the room (a prop, bought at the hub's crate for crystal ore) clears
## it until 06:00. Depths 2 to 6 each take one of MinePlans' floor plans for the day,
## have lifts at depths 3 and 6 (ColonyMine), put depths 4 to 6 behind `mine_deep`, and
## store shoring by depth (storage_id): shoring depth 2 leaves depth 5 buried.
## The Mine camp is in the hub (slice 189, camp.gd). Bad air (slice 184):
## up to one bad-air pocket per depth per day in an unblocked side room; cleared for the
## day with a fan (bought at the hub crate for credits). Old charges (slice 185,
## [ASSUMPTION]): 0-1 per day at depths 1-2, 1-2 at depth 3+ in side rooms not blocked by a rockfall (corridors when all three are);
## refuses finds within CHARGE_REACH_CELLS (Chebyshev, diagonals count) until made safe for the day (free, pays a spent
## detonator). Lost gear and robot parts (slice 186, [ASSUMPTION]): "scrap" finds are redrawn with GEAR_TAG
## (lost_gear at any depth, robot_parts at depth 2+); gauge_blocks is a later slice.

const ZONE: String = "colony_mine"
## Six depths below the hub, as the Lava Tubes and the Aquifer [PLACEHOLDER]: lifts at 3 and 6,
## and 4 to 6 behind the `mine_deep` gate (GameState.mine_deep_problem).
const MAX_DEPTH: int = 6
## The gate row of data/skills.json that holds the lab level for the deep depths.
const DEEP_GATE: String = "mine_deep"
## The hub's way down, the crate and the notice board (all floor in the hub's map).
const HATCH_CELL := Vector2i(8, 16)
const CRATE_CELL := Vector2i(13, 18)
const SIGN_CELL := Vector2i(8, 18)
const WINCH_CELL := Vector2i(14, 15)
## What a shoring prop costs, in shared crystal ore, and how many props a purchase is [PLACEHOLDER].
const GATE_SEALED_TEXT: String = "The gate is sealed. Bram has the key: ask him about the old mine."
const PROP_COST_ORE: int = 2
const PROPS_PER_BUY: int = 1
## One room shored takes this many props [PLACEHOLDER].
const PROPS_PER_ROOM: int = 1
## The most props a farm holds; a save with more is refused, so a purchase stops here [PLACEHOLDER].
const MAX_PROPS: int = 9999
## The rover shores a room from this far from its rockfall, in metres [PLACEHOLDER].
const SHORE_REACH_M: float = 4.0
## The rooms (top left), as the Aquifer's and the Lava Tubes' ROOM_SLOTS: west, east, north.
const ROOMS: Array[Rect2i] = [Rect2i(2, 8, 7, 5), Rect2i(15, 8, 7, 5), Rect2i(8, 1, 7, 5)]
const CARVES: Array[Rect2i] = [Rect2i(8, 15, 7, 4), Rect2i(10, 13, 3, 8), Rect2i(11, 6, 2, 8)]
const LANDING := Rect2i(8, 15, 7, 4)
const PER_ROOM: int = 2
const ON_LANDING: int = 1
## A room's rockfall id is "r" and its room number (0 west, 1 east, 2 north).
const ROCKFALL_IDS: Array[String] = ["r0", "r1", "r2"]
## At least this many rooms are blocked each day, and at most this many [PLACEHOLDER].
const MIN_BLOCKED: int = 1
const MAX_BLOCKED: int = 2
## From this depth down a day always blocks two rooms, and on the last depth all three
## [PLACEHOLDER]. Depths 1 to 3 keep the one-or-two rule.
const TWO_BLOCKED_FROM: int = 4
const ALL_BLOCKED_AT: int = 6
## What shoring a rockfall and opening a colonist's case count under in GameState.action_counts.
const SHORE_COUNT: String = "shore_room"
const CASE_COUNT: String = "open_colonist_case"
## A colonist's case: at most one a day in a side room, on 1 day in CASE_ODDS [PLACEHOLDER].
const CASE: String = "colonist_case"
const CASE_ODDS: int = 2
const CASE_DAY_TAG: int = 400
const CASE_SLOT_TAG: int = 401
## Bad air (slice 184): at most one pocket per depth per day in an unblocked side room [PLACEHOLDER].
## Odds: 1 day in AIR_ODDS_SHALLOW at depths 1-2, every day from AIR_DEEP_FROM down [PLACEHOLDER].
const BAD_AIR_ID: String = "a0"
const BAD_AIR_IDS: Array[String] = ["a0"]
const AIR_DAY_TAG: int = 410
const AIR_SLOT_TAG: int = 411
const AIR_ODDS_SHALLOW: int = 2
const AIR_DEEP_FROM: int = 3
## Refusal & lockout when stepping into an uncleared bad-air pocket [PLACEHOLDER].
const BAD_AIR_LOCKOUT_MIN: int = 15
const AIR_REFUSAL_TEXT: String = "Bad air: your lamp dims and you have to step back."
## Fans sold at the hub crate for credits, used one per pocket [PLACEHOLDER].
const FAN_COST_CREDITS: int = 30
const FANS_PER_BUY: int = 1
const FANS_PER_POCKET: int = 1
const MAX_FANS: int = 9999
## Old charges (slice 185, [ASSUMPTION]): 0-1 at depths 1-2, 1-2 at depth 3+ in side rooms not blocked
## by a rockfall (on corridor floor when all three are), never on a find cell [PLACEHOLDER]. Corridor
## charges at depth 6 are rarely within reach of a find (they live in rooms), and reach ignores walls.
const CHARGE_IDS: Array[String] = ["c0", "c1"]
const CHARGE_DAY_TAG: int = 420
const CHARGE_SLOT_TAG: int = 421
const CHARGE_DEEP_FROM: int = 3
const CHARGE_REACH_CELLS: int = 1
const CHARGE_REFUSAL_TEXT: String = "An old charge sits by it, wires bare. Make it safe first."
const CHARGE_COUNT: String = "make_charge_safe"
const CHARGE_FIND_KIND: String = "old_charges"
const CHARGE_CREDITS_PER_DEPTH: int = 12
## What a colonist's case pays when the farm has found every reference block [PLACEHOLDER].
const CASE_FALLBACK_CREDITS: int = 15
## Lost gear and robot parts (slice 186, [ASSUMPTION]): each "scrap" find is redrawn with
## GEAR_TAG + find index over GEAR_ROLL_MOD (4): 0 -> "lost_gear", 1 -> "robot_parts" at
## depth >= GEAR_ROBOT_MIN_DEPTH (at depth 1 it stays "scrap"), 2-3 -> "scrap" [PLACEHOLDER].
const GEAR_TAG: int = 430
## GEAR_TAG + find index must stay below this: tags 430-439 are the gear draws, 440 on is for later slices.
const GEAR_TAG_LIMIT: int = 440
const GEAR_ROLL_MOD: int = 4
const GEAR_ROBOT_MIN_DEPTH: int = 2
## What a find is, by kind, and what it pays [PLACEHOLDER].
const KINDS: Array[String] = ["ore", "ore", "ore", "mineral", "scrap", "scrap"]
const REWARDS: Dictionary = {
	"ore": { "crystal_ore": 1, "credits": 6 },
	"mineral": { "credits": 14 },
	"scrap": { "credits": 9 },
	"lost_gear": { "credits": 16 },
	"robot_parts": { "credits": 24 },
}
## What a find pays more for each level below depth 1, by kind [PLACEHOLDER]; ore also adds one
## crystal ore for every second level.
const CREDITS_PER_LEVEL: Dictionary = {
	"ore": 3,
	"mineral": 6,
	"scrap": 4,
	"lost_gear": 5,
	"robot_parts": 8,
}
const NAMES: Dictionary = {
	"ore": "stained ore",
	"mineral": "a mineral",
	"scrap": "colony scrap",
	"lost_gear": "lost gear",
	"robot_parts": "robot parts",
	"colonist_case": "a colonist's case",
}

static var _block_cells: Array[Vector2i] = []
static var _block_cells_seed: int = 0
static var _block_cells_ready: bool = false


# --- The hub --------------------------------------------------------------------

static var _hub: PackedStringArray


## The gate approach, shaft-top yard and winch bay [PLACEHOLDER].
static func hub_grid() -> PackedStringArray:
	if _hub.is_empty():
		var cells: Array = _blank_cells()
		for area: Rect2i in [Rect2i(10, 18, 3, 3), Rect2i(7, 15, 7, 4), Rect2i(8, 13, 8, 3)]:
			_carve(cells, area)
		for block: Vector2i in [Vector2i(10, 14), Vector2i(13, 14), Vector2i(10, 16)]:
			cells[block.y][block.x] = "#"
		_hub = _join(cells)
	return _hub


static func hatch_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), HATCH_CELL)


static func crate_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), CRATE_CELL)


static func sign_position() -> Vector3:
	return TunnelRock.at_in(hub_grid(), SIGN_CELL)


static func near_hatch(at: Vector3) -> bool:
	return _near(hatch_position(), at)


static func near_crate(at: Vector3) -> bool:
	return _near(crate_position(), at)


## The fan crate stands beside the prop crate [PLACEHOLDER]. The prompt (ColonyMine) and the
## host's buy_mine_fan both anchor here, so the prompt never outruns the host's reach.
const FAN_CRATE_OFFSET := Vector3(-2.0, 0.0, 0.0)


static func fan_crate_position() -> Vector3:
	return crate_position() + FAN_CRATE_OFFSET


static func near_fan_crate(at: Vector3) -> bool:
	return _near(fan_crate_position(), at)


## True when `at` is closer to the fan crate than to the prop crate (the prompt picks one where the
## reach circles overlap).
static func nearer_fan_crate(at: Vector3) -> bool:
	var fan: Vector3 = fan_crate_position()
	var prop: Vector3 = crate_position()
	return Vector2(fan.x - at.x, fan.z - at.z).length() < Vector2(prop.x - at.x, prop.z - at.z).length()


static func near_sign(at: Vector3) -> bool:
	return _near(sign_position(), at)


static func _near(there: Vector3, at: Vector3) -> bool:
	return Vector2(there.x - at.x, there.z - at.z).length() <= ZoneDepth.REACH_M


# --- The depths --------------------------------------------------------------------

## Depth `depth` on `day`, with the rooms in `shored` (rockfall ids), `air_cleared`
## (pocket ids) and `charges_safe` (charge ids) cleared: { "depth", "day", "grid", "start",
## "rooms", "mouths", "finds", "rockfalls", "bad_air", "charges" }. "room" is -1 for the landing.
## `shored` holds plain rockfall ids ("r0"; see shored_today), `air_cleared` holds plain
## pocket ids ("a0"; see air_cleared_today), `charges_safe` holds plain charge ids ("c0";
## see charges_safe_today). Only depths 1 to MAX_DEPTH exist: any other asks for {}.
static func layout(world_seed: int, depth: int, day: int, shored: Array = [], air_cleared: Array = [], charges_safe: Array = []) -> Dictionary:
	if depth < 1 or depth > MAX_DEPTH:
		return {}
	var base: int = ZoneDepth.stream(world_seed, ZONE, depth, day)
	# Depth 1 is as it was.
	var floor_plan: Dictionary = checked_floor(MinePlans.floor_for(world_seed, depth, day), base, depth) if depth >= 2 else old_floor(base)
	return layout_on(floor_plan, base, depth, day, shored, air_cleared, charges_safe)


static func layout_on(floor_plan: Dictionary, base: int, depth: int, day: int, shored: Array = [], air_cleared: Array = [], charges_safe: Array = []) -> Dictionary:
	var finds: Array = finds_on(floor_plan, base, depth)
	var grid: PackedStringArray = floor_plan["grid"]
	var rooms: Array[Rect2i] = floor_plan["rooms"]
	var mouths: Array[Vector2i] = floor_plan["mouths"]
	var blocked: Array[int] = blocked_rooms(base, depth)
	var rockfalls: Array = []
	var fall_cells: Array[Vector2i] = []
	for room: int in blocked:
		rockfalls.append({ "id": ROCKFALL_IDS[room], "room": room, "cell": mouths[room], "shored": ROCKFALL_IDS[room] in shored })
		fall_cells.append(mouths[room])
	var bad_air: Dictionary = bad_air_pocket(base, depth, blocked, mouths, air_cleared)
	var charges: Array = old_charges(base, depth, grid, rooms, blocked, bad_air, finds, charges_safe, fall_cells)
	var out: Dictionary = { "depth": depth, "day": day, "grid": grid, "start": ZoneDepth.START_CELL, "rooms": rooms, "mouths": mouths,
			"finds": finds, "rockfalls": rockfalls, "bad_air": bad_air, "charges": charges }
	if floor_plan.has("plan"):
		out["plan"] = floor_plan["plan"]
		out["across"] = floor_plan["across"]
	return out


## `dug` when every place on it can be reached, else the old floor.
static func checked_floor(dug: Dictionary, base: int, depth: int) -> Dictionary:
	if _shafts_connected(dug["grid"], used_cells(dug, base, depth), dug["mouths"], finds_on(dug, base, depth), dug["rooms"]):
		return dug
	return old_floor(base)


## The Mine's first floor: three rooms and a trunk. Depth 1 always has it, and a deeper floor falls
## back to it when its plan fails the check. { "grid", "rooms", "mouths", "nooks" }
static func old_floor(base: int) -> Dictionary:
	var cells: Array = _blank_cells()
	for room: Rect2i in ROOMS:
		_carve(cells, room)
	for area: Rect2i in CARVES:
		_carve(cells, area)
	# The passages join the west and east rooms to the trunk; the hash moves each a row.
	var west_y: int = 9 + ZoneDepth.draw(base, 30, 2)
	var east_y: int = 9 + ZoneDepth.draw(base, 31, 2)
	_carve(cells, Rect2i(8, west_y, 5, 2))
	_carve(cells, Rect2i(11, east_y, 5, 2))
	# Where each room's way in is: its edge next to the passage (north: the trunk's top).
	var mouths: Array[Vector2i] = [Vector2i(8, west_y), Vector2i(15, east_y), Vector2i(11, 5)]
	var nooks: Array[Vector2i] = []
	return { "grid": _join(cells), "rooms": ROOMS.duplicate(), "mouths": mouths, "nooks": nooks }


## The cells of a floor no find may take: the start, the way up, today's rockfalls and, below depth 1
## (which is as it was), the hatch and the lift with the cells beside them.
static func used_cells(floor_plan: Dictionary, base: int, depth: int) -> Array[Vector2i]:
	var used: Array[Vector2i] = [ZoneDepth.START_CELL, ZoneDepth.UP_CELL]
	if depth >= 2:
		used.append_array(ZoneDepth._kept_clear(depth))
	for room: int in blocked_rooms(base, depth):
		used.append(floor_plan["mouths"][room])
	return used


static func finds_on(floor_plan: Dictionary, base: int, depth: int) -> Array:
	return _finds(base, floor_plan["grid"], floor_plan["rooms"], used_cells(floor_plan, base, depth), depth, floor_plan["nooks"])


## The step from a room's mouth marker to the mouth's other cell.
static func across_of(layout_data: Dictionary, room: int) -> Vector2i:
	var across: Array = layout_data.get("across", [])
	if room >= 0 and room < across.size():
		return across[room]
	return Vector2i.RIGHT if room == 2 else Vector2i.DOWN


## Check the floor plan before using it. Rockfall markers participate as floor targets.
static func _shafts_connected(grid: PackedStringArray, kept: Array[Vector2i], mouths: Array[Vector2i], finds: Array, rooms: Array[Rect2i] = ROOMS) -> bool:
	if finds.size() != find_count():
		return false
	var bounds := Rect2i(0, 0, ZoneDepth.WIDTH, ZoneDepth.HEIGHT)
	var queue: Array[Vector2i] = [ZoneDepth.START_CELL]
	var seen: Dictionary = {ZoneDepth.START_CELL: true}
	if grid[ZoneDepth.START_CELL.y][ZoneDepth.START_CELL.x] != ".":
		return false
	var head: int = 0
	while head < queue.size():
		var cell: Vector2i = queue[head]
		head += 1
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var next: Vector2i = cell + step
			if bounds.has_point(next) and not seen.has(next) and grid[next.y][next.x] == ".":
				seen[next] = true
				queue.append(next)
	if not seen.has(LANDING.get_center()):
		return false
	for room: Rect2i in rooms:
		# Every floor cell of a side room, so no pillar shuts part of one off.
		for cell: Vector2i in ZoneDepth._floor_cells(grid, room):
			if not seen.has(cell):
				return false
	for cell: Vector2i in kept + mouths:
		if not seen.has(cell):
			return false
	for find: Dictionary in finds:
		if not seen.has(find["cell"]):
			return false
	return true


## Today's depth: the rooms the farm has shored, bad-air pockets cleared, and old charges
## made safe today are open.
static func layout_today(world_seed: int, depth: int, day: int) -> Dictionary:
	return layout(world_seed, depth, day, shored_today(GameState.rooms_shored, day, depth), air_cleared_today(GameState.air_cleared, day, depth), charges_safe_today(GameState.charges_safe, day, depth))


## Which rooms (numbers, in order) the rockfall blocks on the day this stream is for
## [PLACEHOLDER rule]: one room, or two, from the hash at depths 1 to 3; always two from
## depth 4 (TWO_BLOCKED_FROM); all three at the last depth (ALL_BLOCKED_AT). The draws and
## their tags are the same at every depth, so depth 1 is as it was.
static func blocked_rooms(base: int, depth: int = 1) -> Array[int]:
	var first: int = ZoneDepth.draw(base, 301, ROOMS.size())
	var out: Array[int] = [first]
	var second: int = (first + 1 + ZoneDepth.draw(base, 302, ROOMS.size() - 1)) % ROOMS.size()
	if depth >= TWO_BLOCKED_FROM or MIN_BLOCKED + ZoneDepth.draw(base, 300, MAX_BLOCKED - MIN_BLOCKED + 1) >= 2:
		out.append(second)
		if depth >= ALL_BLOCKED_AT:
			out.append(ROOMS.size() * (ROOMS.size() - 1) / 2 - first - second)
	out.sort()
	return out


## The finds: PER_ROOM in each room and ON_LANDING on the landing, never on the start,
## the way up or a rockfall. Ids are "d<depth>_f<number>" in this order (as the other zones'
## are); "room" is the room's number, or -1 on the landing. On case days (has_case), one
## side-room find becomes a colonist's case so a rockfall can bury it.
static func _finds(base: int, grid: PackedStringArray, rooms: Array[Rect2i], used_in: Array[Vector2i], depth: int = 1, nooks: Array[Vector2i] = []) -> Array:
	var finds: Array = []
	var room_slots: Array[int] = []
	var used: Array[Vector2i] = used_in.duplicate()
	var places: Array = []
	for index: int in rooms.size():
		places.append([rooms[index], PER_ROOM, index])
	places.append([LANDING, ON_LANDING, -1])
	for area: Array in places:
		var options: Array[Vector2i] = ZoneDepth._floor_cells(grid, area[0])
		if int(area[2]) < 0 and not nooks.is_empty():
			options = nooks  # a floor with dead ends keeps its open find in one of them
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
			var room: int = int(area[2])
			if room >= 0:
				room_slots.append(index)
			var kind: String = KINDS[ZoneDepth.draw(base, 200 + index, KINDS.size())]
			if kind == "scrap":
				kind = gear_kind(base, index, depth)
			finds.append({ "id": ZoneDepth.find_id(index, depth), "kind": kind,
					"cell": cell, "room": room })
	if not room_slots.is_empty() and has_case(base):
		var chosen: int = room_slots[ZoneDepth.draw(base, CASE_SLOT_TAG, room_slots.size())]
		(finds[chosen] as Dictionary)["kind"] = CASE
	return finds


## Redraws a "scrap" find at `index` and `depth` [ASSUMPTION]: 0 -> "lost_gear",
## 1 -> "robot_parts" at depth >= GEAR_ROBOT_MIN_DEPTH (at depth 1 it stays "scrap"),
## 2-3 -> "scrap" [PLACEHOLDER].
static func gear_kind(base: int, index: int, depth: int) -> String:
	var roll: int = ZoneDepth.draw(base, GEAR_TAG + index, GEAR_ROLL_MOD)
	if roll == 0:
		return "lost_gear"
	if roll == 1 and depth >= GEAR_ROBOT_MIN_DEPTH:
		return "robot_parts"
	return "scrap"


## True on days whose stream places a colonist's case in one of the side rooms [PLACEHOLDER].
static func has_case(base: int) -> bool:
	return ZoneDepth.draw(base, CASE_DAY_TAG, CASE_ODDS) == 0


static func find_count() -> int:
	return PER_ROOM * ROOMS.size() + ON_LANDING


## What a find pays: { "crystal_ore": n, "credits": n }, only what it has. It pays more
## for each level below depth 1 (CREDITS_PER_LEVEL), so a deeper find is always worth more.
static func reward(kind: String, depth: int = 1) -> Dictionary:
	var pay: Dictionary = (REWARDS.get(kind, {}) as Dictionary).duplicate()
	var levels: int = maxi(depth - 1, 0)
	if levels > 0 and pay.has("credits"):
		pay["credits"] = int(pay["credits"]) + int(CREDITS_PER_LEVEL.get(kind, 0)) * levels
	if levels > 1 and kind == "ore":
		pay["crystal_ore"] = int(pay.get("crystal_ore", 0)) + (levels >> 1)
	return pay


static func reward_text(kind: String, depth: int = 1) -> String:
	if kind == CASE:
		return "Took %s: a reference block." % NAMES.get(kind, kind)
	var parts: PackedStringArray = []
	var pay: Dictionary = reward(kind, depth)
	if pay.has("crystal_ore"):
		parts.append("%d crystal ore" % int(pay["crystal_ore"]))
	if pay.has("credits"):
		parts.append("%s CR" % SP811.integer(int(pay["credits"])))
	return "Took %s: %s." % [NAMES.get(kind, kind), " and ".join(parts)]


static func case_fallback_reply() -> String:
	return "Took a colonist's case: your gauge block set is full already, so you keep %s CR." % SP811.integer(CASE_FALLBACK_CREDITS)


static func is_case_fallback_reply(text: String) -> bool:
	return text == case_fallback_reply()


## Every farm cell holding a buried reference block for `world_seed`, in sorted (x, y) order.
static func block_cells(world_seed: int) -> Array[Vector2i]:
	if not _block_cells_ready or _block_cells_seed != world_seed:
		_block_cells.clear()
		_block_cells_seed = world_seed
		_block_cells_ready = true
		@warning_ignore("integer_division")
		var edge: int = Terrain.OLD_HALF_M / Terrain.CELL_M - 1
		for x: int in range(-edge, edge):
			for y: int in range(-edge, edge):
				var cell := Vector2i(x, y)
				if not ReferenceBlock.at(world_seed, cell).is_empty():
					_block_cells.append(cell)
	return _block_cells


## The hub notice board's lines for the Colony Mine's quests (`zone`: `colony_mine`).
static func board_lines(quests: Array, farm_state: Dictionary, own_state: Dictionary) -> Array[String]:
	return NoticeBoard.lines(quests, farm_state, own_state, "zone", ZONE)


# --- The collapse ---------------------------------------------------------------

## The rockfall with this id in a layout, or {}.
static func rockfall_in(layout_data: Dictionary, rockfall_id: String) -> Dictionary:
	for fall: Variant in layout_data.get("rockfalls", []):
		if fall is Dictionary and str(fall["id"]) == rockfall_id:
			return fall
	return {}


## Why a find can't be taken for the rock on it, or "": its room is behind a rockfall
## that has not been shored. A find on the landing is never blocked.
static func blocked_problem(layout_data: Dictionary, find_id_text: String) -> String:
	var find: Dictionary = ZoneDepth.find_in(layout_data, find_id_text)
	if find.is_empty():
		return ""
	for fall: Variant in layout_data.get("rockfalls", []):
		if fall is Dictionary and int(fall["room"]) == int(find.get("room", -1)) and not bool(fall["shored"]):
			return "A rockfall has buried that room today. It needs shoring first."
	return ""


## A rockfall's place in metres on the map the scene uses.
static func rockfall_position(fall: Dictionary) -> Vector3:
	return TunnelRock.at_in(ZoneDepth._blank(), fall["cell"])


## Why the farm can't buy shoring props, or "". Pure: GameState passes what it has.
static func buy_problem(place: String, depth: int, ore: int, near_crate_now: bool, held: int = 0) -> String:
	if place != ZONE or depth != 0:
		return "Shoring props are sold at the crate in the Colony Mine's hub."
	if not near_crate_now:
		return "The rover is too far from the crate."
	if held + PROPS_PER_BUY > MAX_PROPS:
		return "The farm holds as many shoring props as it can."
	if ore < PROP_COST_ORE:
		return "A shoring prop costs %d crystal ore." % PROP_COST_ORE
	return ""


## Why the rover can't shore `rockfall_id` today, or "".
static func shore_problem(layout_data: Dictionary, rockfall_id: String, shored: Array, props: int, at: Vector3) -> String:
	var fall: Dictionary = rockfall_in(layout_data, rockfall_id)
	if fall.is_empty():
		return "There is no rockfall '%s' here today." % rockfall_id
	if rockfall_id in shored or bool(fall["shored"]):
		return "That room is shored already."
	if props < PROPS_PER_ROOM:
		return "The farm has no shoring props. The crate in the hub sells them."
	var there: Vector3 = rockfall_position(fall)
	if Vector2(there.x - at.x, there.z - at.z).length() > SHORE_REACH_M + ZoneDepth.HOST_REACH_SLACK_M:
		return "The rover is too far from that rockfall."
	return ""


## How a rockfall id is stored in `rooms_shored`: plain at depth 1 (old saves read as before),
## "d<depth>_<id>" below, so shoring depth 2 leaves depth 5 buried.
static func storage_id(depth: int, plain: String) -> String:
	return plain if depth <= 1 else "d%d_%s" % [depth, plain]


## Every id a saved `rooms_shored` may hold for `plain_ids`.
static func storage_ids(plain_ids: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for depth: int in range(1, MAX_DEPTH + 1):
		for plain: String in plain_ids:
			out.append(storage_id(depth, plain))
	return out


## The plain rockfall ids shored at `depth` on `day` (a record of another day is no longer
## true; another depth's ids are not this depth's).
static func shored_today(shored: Dictionary, day: int, depth: int = 1) -> Array:
	var out: Array = []
	for plain: String in ROCKFALL_IDS:
		if storage_id(depth, plain) in ZoneDepth.taken_today(shored, ZONE, day):
			out.append(plain)
	return out


## Why a saved `rooms_shored` can't be, or "". Shape only: a past day is dropped on load.
static func shored_problem(shored: Variant) -> String:
	return _zone_ids_problem(shored, "rooms_shored", storage_ids(ROCKFALL_IDS), "a rockfall's")


static func _zone_ids_problem(raw: Variant, field: String, valid_ids: Array[String], label: String) -> String:
	if not raw is Dictionary:
		return "'%s' is not a dictionary." % field
	for zone: Variant in raw:
		var entry: Variant = raw[zone]
		if not zone is String or zone != ZONE or not entry is Dictionary:
			return "'%s' has an entry that is not the Mine's record." % field
		var day: Variant = entry.get("day")
		if not day is int or day < 0:
			return "'%s' has a day that is not a day." % field
		var ids: Variant = entry.get("ids")
		if not ids is Array:
			return "'%s' has ids that are not a list." % field
		var seen: Array[String] = []
		for id: Variant in ids:
			if not id is String or not id in valid_ids or id in seen:
				return "'%s' has an id that is not %s, or has it twice." % [field, label]
			seen.append(id)
	return ""


## True if the rockfall in reach should be offered instead of `find_id`: the find's room is
## still buried, so the find cannot be taken yet.
static func prefer_rockfall(layout_data: Dictionary, find_id: String, fall_in_reach: bool) -> bool:
	return fall_in_reach and blocked_problem(layout_data, find_id) != ""


## Why a saved `mine_props` can't be, or "".
static func props_problem(props: Variant) -> String:
	if not props is int or props < 0 or props > MAX_PROPS:
		return "'mine_props' is not a number of props."
	return ""


# --- Bad air --------------------------------------------------------------------

## True when `base` at `depth` rolls a bad-air pocket [PLACEHOLDER]: 1 day in AIR_ODDS_SHALLOW
## at depths 1-2, every day at AIR_DEEP_FROM and below.
static func has_bad_air(base: int, depth: int) -> bool:
	if depth < 1 or depth > MAX_DEPTH:
		return false
	if depth >= AIR_DEEP_FROM:
		return true
	return ZoneDepth.draw(base, AIR_DAY_TAG, AIR_ODDS_SHALLOW) == 0


## Today's bad-air pocket at `depth`, in one side room NOT blocked by a rockfall:
## { "id": "a0", "room": int, "cell": Vector2i, "cleared": bool }, or {} if none.
static func bad_air_pocket(base: int, depth: int, blocked: Array[int], mouths: Array[Vector2i], cleared: Array = []) -> Dictionary:
	if not has_bad_air(base, depth):
		return {}
	var open_rooms: Array[int] = []
	for i: int in ROOMS.size():
		if not i in blocked:
			open_rooms.append(i)
	if open_rooms.is_empty():
		return {}
	var room: int = open_rooms[ZoneDepth.draw(base, AIR_SLOT_TAG, open_rooms.size())]
	return {
		"id": BAD_AIR_ID,
		"room": room,
		"cell": mouths[room],
		"cleared": BAD_AIR_ID in cleared,
	}


## The room rect of today's bad-air pocket in `layout_data`, or Rect2i() if none.
static func pocket_rect(layout_data: Dictionary) -> Rect2i:
	var pocket: Variant = layout_data.get("bad_air", {})
	if not pocket is Dictionary or (pocket as Dictionary).is_empty():
		return Rect2i()
	var room: int = int((pocket as Dictionary).get("room", -1))
	var rooms: Array = layout_data.get("rooms", ROOMS)
	if room < 0 or room >= rooms.size():
		return Rect2i()
	return rooms[room] as Rect2i


## True when `at` is inside an uncleared bad-air pocket room in `layout_data`.
static func in_pocket(layout_data: Dictionary, at: Vector3) -> bool:
	var pocket: Variant = layout_data.get("bad_air", {})
	if not pocket is Dictionary or (pocket as Dictionary).is_empty():
		return false
	if bool((pocket as Dictionary).get("cleared", false)):
		return false
	var rect: Rect2i = pocket_rect(layout_data)
	if rect.size == Vector2i.ZERO:
		return false
	return rect.has_point(ZoneHazards.cell_of(at))


## A bad-air pocket's edge place in metres on the map the scene uses.
static func pocket_position(pocket: Dictionary) -> Vector3:
	return TunnelRock.at_in(ZoneDepth._blank(), pocket["cell"])


## Why a find can't be taken for bad air, or "": its room has an uncleared bad-air pocket.
static func air_problem(layout_data: Dictionary, find_id_text: String) -> String:
	var pocket: Variant = layout_data.get("bad_air", {})
	if not pocket is Dictionary or (pocket as Dictionary).is_empty():
		return ""
	if bool((pocket as Dictionary).get("cleared", false)):
		return ""
	var find: Dictionary = ZoneDepth.find_in(layout_data, find_id_text)
	if find.is_empty():
		return ""
	if int(find.get("room", -1)) == int((pocket as Dictionary).get("room", -2)):
		return AIR_REFUSAL_TEXT
	return ""


## Why a player is locked out of taking finds in the Mine until `until_stamp` [PLACEHOLDER].
static func lockout_problem(until_stamp: float, now_stamp: float) -> String:
	if until_stamp <= now_stamp:
		return ""
	var left_min: int = mini(BAD_AIR_LOCKOUT_MIN, maxi(1, ceili((until_stamp - now_stamp) * 1440.0 - 1e-6)))
	return "Still catching your breath (%s)." % Shuttle.span_text(left_min / 60.0)


## Why a find in `layout_data` can't be taken, in take_find's order: lockout, rockfall, air,
## old charge. Only the air refusal (AIR_REFUSAL_TEXT) starts a lockout.
static func find_problem(layout_data: Dictionary, find_id_text: String, until_stamp: float, now_stamp: float) -> String:
	var reason: String = lockout_problem(until_stamp, now_stamp)
	if reason == "":
		reason = blocked_problem(layout_data, find_id_text)
	if reason == "":
		reason = air_problem(layout_data, find_id_text)
	if reason == "":
		reason = charge_problem(layout_data, find_id_text)
	return reason


## Which hub crate `at` is at: "fan", "prop" or "". Where both reach circles hold, the nearer
## wins and a tie goes to the prop crate.
static func crate_kind_near(at: Vector3) -> String:
	var fan: bool = near_fan_crate(at)
	var prop: bool = near_crate(at)
	if fan and (not prop or nearer_fan_crate(at)):
		return "fan"
	return "prop" if prop else ""


## "1 fan", "2 fans", "0 fans".
static func counted(count: int, thing: String) -> String:
	return "%d %s%s" % [count, thing, "" if count == 1 else "s"]


## Why the farm can't buy a fan at the hub crate, or "".
static func buy_fan_problem(place: String, depth: int, credits_now: int, near_crate_now: bool, held: int = 0) -> String:
	if place != ZONE or depth != 0:
		return "Fans are sold at the crate in the Colony Mine's hub."
	if not near_crate_now:
		return "The rover is too far from the crate."
	if held + FANS_PER_BUY > MAX_FANS:
		return "The farm holds as many fans as it can."
	if credits_now < FAN_COST_CREDITS:
		return "A fan costs %d CR." % FAN_COST_CREDITS
	return ""


## Why the rover can't clear `pocket_id` with a fan today, or "".
static func clear_air_problem(layout_data: Dictionary, pocket_id: String, cleared: Array, fans: int, at: Vector3) -> String:
	var pocket: Variant = layout_data.get("bad_air", {})
	if not pocket is Dictionary or (pocket as Dictionary).is_empty() or str((pocket as Dictionary).get("id", "")) != pocket_id:
		return "There is no bad-air pocket '%s' here today." % pocket_id
	if pocket_id in cleared or bool((pocket as Dictionary).get("cleared", false)):
		return "That bad-air pocket is cleared already."
	if fans < FANS_PER_POCKET:
		return "The farm has no fans. The crate in the hub sells them."
	var there: Vector3 = pocket_position(pocket as Dictionary)
	if Vector2(there.x - at.x, there.z - at.z).length() > SHORE_REACH_M + ZoneDepth.HOST_REACH_SLACK_M:
		return "The rover is too far from that bad-air pocket."
	return ""


## The plain pocket ids cleared at `depth` on `day`.
static func air_cleared_today(cleared: Dictionary, day: int, depth: int = 1) -> Array:
	var out: Array = []
	for plain: String in BAD_AIR_IDS:
		if storage_id(depth, plain) in ZoneDepth.taken_today(cleared, ZONE, day):
			out.append(plain)
	return out


## Why a saved `air_cleared` can't be, or "". Shape only: a past day is dropped on load.
static func air_cleared_problem(cleared: Variant) -> String:
	return _zone_ids_problem(cleared, "air_cleared", storage_ids(BAD_AIR_IDS), "a bad-air pocket's")


## True if the bad-air pocket in reach should be offered instead of `find_id`.
static func prefer_bad_air(layout_data: Dictionary, find_id: String, pocket_in_reach: bool) -> bool:
	return pocket_in_reach and air_problem(layout_data, find_id) != ""


## Why a saved `mine_fans` can't be, or "".
static func fans_problem(fans: Variant) -> String:
	if not fans is int or fans < 0 or fans > MAX_FANS:
		return "'mine_fans' is not a number of fans."
	return ""


# --- Old charges (slice 185, [ASSUMPTION]) -------------------------------------

## How many old charges `base` at `depth` rolls [PLACEHOLDER]: 0-1 at depths 1-2, 1-2 at depth 3+.
static func charge_count(base: int, depth: int) -> int:
	if depth < 1 or depth > MAX_DEPTH:
		return 0
	var roll: int = ZoneDepth.draw(base, CHARGE_DAY_TAG, 2)
	return 1 + roll if depth >= CHARGE_DEEP_FROM else roll


## Today's old charges at `depth`: [{ "id": "c0", "room": int, "cell": Vector2i, "safe": bool }, ...],
## on floor cells inside side rooms not blocked by a rockfall (the bad-air pocket's room is fine,
## its pocket cell is not), never on a find cell. With no side room left (every room blocked, depth 6)
## they go on the carved corridors' floor (room -1) outside the landing, never in a ROOMS rect,
## off the lift, hatch, start and way-up cells and off rockfall markers and their neighbours. Depends only on the hash-drawn rockfalls and pocket, never on shoring or
## clearing, so ids and cells hold all day. Empty array only when none are rolled.
static func old_charges(base: int, depth: int, grid: PackedStringArray, rooms: Array[Rect2i],
		blocked: Array[int], bad_air: Dictionary, finds: Array, safe: Array, fall_cells: Array[Vector2i]) -> Array:
	var want: int = mini(charge_count(base, depth), CHARGE_IDS.size())
	if want <= 0:
		return []
	var pocket_cell := Vector2i(-1, -1)
	if not bad_air.is_empty():
		pocket_cell = bad_air.get("cell", pocket_cell)
	var find_cells: Array[Vector2i] = []
	for find: Variant in finds:
		if find is Dictionary:
			find_cells.append((find as Dictionary)["cell"])
	var candidates: Array[Dictionary] = []
	for i: int in rooms.size():
		if i in blocked:
			continue
		for cell: Vector2i in ZoneDepth._floor_cells(grid, rooms[i]):
			if not cell in find_cells and cell != pocket_cell:
				candidates.append({ "room": i, "cell": cell })
	if candidates.is_empty():
		var kept: Array[Vector2i] = ZoneDepth._kept_clear(depth)
		for cell: Vector2i in ZoneDepth._floor_cells(grid, Rect2i(0, 0, ZoneDepth.WIDTH, ZoneDepth.HEIGHT)):
			if LANDING.has_point(cell) or cell in find_cells or cell in kept or cell == ZoneDepth.START_CELL or cell == ZoneDepth.UP_CELL:
				continue
			var in_room: bool = false
			for room_rect: Rect2i in rooms:
				in_room = in_room or room_rect.has_point(cell)
			var by_fall: bool = false
			for fall_cell: Vector2i in fall_cells:
				by_fall = by_fall or maxi(absi(cell.x - fall_cell.x), absi(cell.y - fall_cell.y)) <= 1
			if not in_room and not by_fall:
				candidates.append({ "room": -1, "cell": cell })
	var out: Array = []
	for idx: int in want:
		if candidates.is_empty():
			break
		var chosen: int = ZoneDepth.draw(base, CHARGE_SLOT_TAG + idx, candidates.size())
		var pick: Dictionary = candidates[chosen]
		candidates.remove_at(chosen)
		var cid: String = CHARGE_IDS[idx]
		out.append({
			"id": cid,
			"room": int(pick["room"]),
			"cell": pick["cell"],
			"safe": cid in safe,
		})
	return out


## The id of the nearest unsafe old charge within SHORE_REACH_M of `at`, or "".
static func charge_in_reach(layout_data: Dictionary, at: Vector3) -> String:
	var best: String = ""
	var best_d: float = INF
	for charge: Variant in layout_data.get("charges", []):
		if charge is Dictionary and not bool((charge as Dictionary).get("safe", false)):
			var there: Vector3 = charge_position(charge as Dictionary)
			var d: float = Vector2(there.x - at.x, there.z - at.z).length()
			if d <= SHORE_REACH_M and d < best_d:
				best_d = d
				best = str((charge as Dictionary)["id"])
	return best


## True if an uncleared bad-air pocket is within SHORE_REACH_M of `at`.
static func pocket_in_reach(layout_data: Dictionary, at: Vector3) -> bool:
	var pocket: Variant = layout_data.get("bad_air", {})
	if not pocket is Dictionary or (pocket as Dictionary).is_empty() or bool((pocket as Dictionary).get("cleared", false)):
		return false
	var there: Vector3 = pocket_position(pocket as Dictionary)
	return Vector2(there.x - at.x, there.z - at.z).length() <= SHORE_REACH_M


## Which hazard the prompt offers when several are in reach: rockfall, then bad air, then charge.
static func hazard_kind(fall_near: bool, air_near: bool, charge_near: bool) -> String:
	if fall_near:
		return "rockfall"
	if air_near:
		return "bad_air"
	return "charge" if charge_near else ""


## The old charge with `charge_id` in `layout_data`, or {}.
static func charge_in(layout_data: Dictionary, charge_id: String) -> Dictionary:
	for charge: Variant in layout_data.get("charges", []):
		if charge is Dictionary and str((charge as Dictionary).get("id", "")) == charge_id:
			return charge as Dictionary
	return {}


## An old charge's place in metres on the map the scene uses.
static func charge_position(charge: Dictionary) -> Vector3:
	return TunnelRock.at_in(ZoneDepth._blank(), charge["cell"])


## Why a find can't be taken for an unsafe old charge within CHARGE_REACH_CELLS (Chebyshev), or "".
static func charge_problem(layout_data: Dictionary, find_id_text: String) -> String:
	var find: Dictionary = ZoneDepth.find_in(layout_data, find_id_text)
	if find.is_empty():
		return ""
	var find_cell: Vector2i = find["cell"]
	for charge: Variant in layout_data.get("charges", []):
		if not charge is Dictionary or bool((charge as Dictionary).get("safe", false)):
			continue
		var there: Vector2i = (charge as Dictionary)["cell"]
		if maxi(absi(there.x - find_cell.x), absi(there.y - find_cell.y)) <= CHARGE_REACH_CELLS:
			return CHARGE_REFUSAL_TEXT
	return ""


## Why the rover can't make `charge_id` safe today, or "".
static func make_safe_problem(layout_data: Dictionary, charge_id: String, safe: Array, at: Vector3) -> String:
	var charge: Dictionary = charge_in(layout_data, charge_id)
	if charge.is_empty():
		return "There is no old charge '%s' here today." % charge_id
	if charge_id in safe or bool(charge.get("safe", false)):
		return "That old charge is safe already."
	var there: Vector3 = charge_position(charge)
	if Vector2(there.x - at.x, there.z - at.z).length() > SHORE_REACH_M + ZoneDepth.HOST_REACH_SLACK_M:
		return "The rover is too far from that old charge."
	return ""


## What making an old charge safe pays in credits (a spent detonator) [PLACEHOLDER].
static func charge_reward_credits(depth: int) -> int:
	return CHARGE_CREDITS_PER_DEPTH * maxi(depth, 1)


## The plain charge ids made safe at `depth` on `day`.
static func charges_safe_today(safe: Dictionary, day: int, depth: int = 1) -> Array:
	var out: Array = []
	for plain: String in CHARGE_IDS:
		if storage_id(depth, plain) in ZoneDepth.taken_today(safe, ZONE, day):
			out.append(plain)
	return out


## Why a saved `charges_safe` can't be, or "". Shape only: a past day is dropped on load.
static func charges_safe_problem(safe: Variant) -> String:
	return _zone_ids_problem(safe, "charges_safe", storage_ids(CHARGE_IDS), "an old charge's")


## True if the unsafe old charge in reach should be offered instead of `find_id`.
static func prefer_charge(layout_data: Dictionary, find_id: String, charge_in_reach: bool) -> bool:
	return charge_in_reach and charge_problem(layout_data, find_id) != ""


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
