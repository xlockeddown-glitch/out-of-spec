class_name PhobosDepth2
extends RefCounted
## Phobos depth 2 ("Station deck 2", slice 270): a second deck of rooms under Station
## deck 1, reached by the lift in deck 1's trunk. Pure layout from the integer hash of
## (farm seed, "phobos", 2, day), reseeded at 06:00, always reachable on foot. A few daily
## finds of deck 1's kinds, which pay a little more this far down, and the old crew's notes.
## Finds are taken with GameState.take_phobos_find and kept in phobos_finds_taken beside
## deck 1's, under ids of their own (d2_*). Dust from the trip down cuts their pay as on
## deck 1; the wipe stop is up there. The 3D scene is PhobosDeep2.
## Every number, size, and line of text is a [PLACEHOLDER].

const ZONE: String = Shuttle.PHOBOS
const DEPTH: int = 2

## Grid dimensions and cell size in metres [PLACEHOLDER]. Same footprint as deck 1.
const WIDTH: int = 15
const HEIGHT: int = 13
const CELL_M: float = 3.0
const WALL_HEIGHT_M: float = 3.6
const REACH_M: float = 6.0

## Fixed north-centre arrival room: lift up and walker start [PLACEHOLDER].
const ARRIVAL_ROOM := Rect2i(5, 1, 5, 4)
const LIFT_CELL := Vector2i(7, 2)
const START_CELL := Vector2i(7, 3)

## Small trunk south of the arrival room and three 4 x 4 side rooms [PLACEHOLDER].
const TRUNK := Rect2i(6, 5, 3, 3)
const ROOM_SIZE := Vector2i(4, 4)
const ROOM_SLOTS: Array[Vector2i] = [
	Vector2i(1, 8),
	Vector2i(6, 8),
	Vector2i(10, 8),
]

## Hand-made 4 x 4 room pieces: '#' bulkhead wall, '.' floor [PLACEHOLDER].
## Every floor cell is connected to all four edges regardless of horizontal flip.
const PIECES: Array = [
	["....", ".#..", "....", "...."],
	["#...", "....", "....", "...#"],
	["....", "....", "..#.", "...."],
	["....", ".##.", "....", "...."],
]

## Daily finds: 2 to 4 a day, of deck 1's kinds. The first is always station data, so every
## day's deck holds at least one crew note [PLACEHOLDER].
const MIN_FINDS: int = 2
const MAX_FINDS: int = 4
const NOTE_KIND: String = "station_data"
## Added to deck 1's pay for the same kind, as the mine and the lava tubes add for each depth [PLACEHOLDER].
const EXTRA_CREDITS: int = 8

## What the old crew left in the station data: one note shown when a find is taken. The pages
## turn by NOTES_PER_DAY each day, so 12 days in a row start on 12 different notes [PLACEHOLDER].
const NOTES_PER_DAY: int = 5
const NOTES: Array[String] = [
	"The scale was calibrated on Mars. Up here it says I have lost weight. I have not.",
	"Repeatability is excellent. We get the same wrong answer every time.",
	"Dust in the lens, dust in the encoder, dust in the tea. Only the tea still reads right.",
	"Stock count: one more tank than spiders. Checked the tanks. Then I checked my boots.",
	"Missed the shuttle by four minutes. Next window in eleven hours. Taught the robot to play cards.",
	"The torque wrench is a month overdue. Someone has turned its sticker to the wall.",
	"Dropped a wrench. Had time to apologise to it before it landed.",
	"Read the gauge three times and wrote down the one I liked. Crossed it out. Wrote down all three.",
	"The robot wins at cards. It says it is not counting them. It is a counting robot.",
	"The smallest gauge block is missing. It was very small. That was the whole problem.",
	"Night shift says the hum is the pump. There is no pump on this deck.",
	"Somebody rounded before the last step. We know who. They know who.",
]

## UI & HUD lines [PLACEHOLDER].
const TITLE_TEXT: String = "PHOBOS // STATION DECK 2"
const LIFT_UP_HINT: String = "Lift up to Station deck 1"
## %s is the key or button (NearUse.line).
const AMBIENT_HINT: String = "These are the old crew's workrooms on Station deck 2. The lift goes back up. Walk up to it, or to a find, and press %s."
const DUSTY_TEXT: String = "Still dusty from the way down (%d %% less find pay). The wipe stop is up on deck 1." % PhobosDepth.DUST_CUT_PCT
const NOTE_TEXT: String = "%s The old crew's note: \"%s\""
const TOO_FAR_TEXT: String = "Move closer."


## Depth 2 layout for `world_seed` on `day`:
## { "depth", "day", "grid" (PackedStringArray, WIDTH x HEIGHT), "start", "lift", "rooms" (Array[Rect2i]),
##   "finds" (Array of { "id", "kind", "cell", "note" }) }.
## Pure integer hash (ZoneDepth.stream / ZoneDepth.draw), never Godot RNG.
static func layout(world_seed: int, day: int) -> Dictionary:
	var base: int = ZoneDepth.stream(world_seed, ZONE, DEPTH, day)
	var picks: Array[int] = []
	var flips: Array[int] = []
	for slot: int in ROOM_SLOTS.size():
		picks.append(ZoneDepth.draw(base, 10 + slot, PIECES.size()))
		flips.append(ZoneDepth.draw(base, 20 + slot, 2))
	var out: Dictionary = layout_from(day, picks, flips, ZoneDepth.draw(base, 30, 2), ZoneDepth.draw(base, 31, 2))
	out["finds"] = _finds(world_seed, day, base, out["grid"], out["rooms"])
	return out


## The layout for explicit draws: one PIECES index and one flip (0/1) per room slot, then the
## west and east drop shifts (0/1). `layout` hashes these and adds the finds; tests enumerate
## every combination.
static func layout_from(day: int, picks: Array[int], flips: Array[int], west_shift: int, east_shift: int) -> Dictionary:
	var cells: Array = []
	for y: int in HEIGHT:
		var row: Array = []
		row.resize(WIDTH)
		row.fill("#")
		cells.append(row)

	var rooms: Array[Rect2i] = []
	for slot: int in ROOM_SLOTS.size():
		var piece: Array = PIECES[picks[slot]]
		var flipped: bool = flips[slot] == 1
		var room := Rect2i(ROOM_SLOTS[slot], ROOM_SIZE)
		rooms.append(room)
		for y: int in ROOM_SIZE.y:
			var line: String = piece[y]
			for x: int in ROOM_SIZE.x:
				var at_x: int = ROOM_SIZE.x - 1 - x if flipped else x
				_put(cells, room.position + Vector2i(x, y), line[at_x])

	_carve(cells, ARRIVAL_ROOM)
	_carve(cells, TRUNK)

	# Hash-shifted passages: the middle room hangs straight under the trunk; the side
	# rooms join it by a corridor along the trunk's south rows and a drop into the room.
	_carve(cells, Rect2i(7, 7, 2, 3))
	var west_x: int = 2 + west_shift
	var east_x: int = 11 + east_shift
	_carve(cells, Rect2i(4, 6, 3, 2))
	_carve(cells, Rect2i(8, 6, 3, 2))
	_carve(cells, Rect2i(west_x, 6, 2, 4))
	_carve(cells, Rect2i(east_x, 6, 2, 4))

	_put(cells, LIFT_CELL, ".")
	_put(cells, START_CELL, ".")

	var grid := PackedStringArray()
	for row: Array in cells:
		grid.append("".join(row))

	return {
		"depth": DEPTH,
		"day": day,
		"grid": grid,
		"start": START_CELL,
		"lift": LIFT_CELL,
		"rooms": rooms,
	}


static func _put(cells: Array, cell: Vector2i, tile: String) -> void:
	if cell.y >= 0 and cell.y < HEIGHT and cell.x >= 0 and cell.x < WIDTH:
		cells[cell.y][cell.x] = tile


static func _carve(cells: Array, area: Rect2i) -> void:
	for y: int in range(area.position.y, area.end.y):
		for x: int in range(area.position.x, area.end.x):
			_put(cells, Vector2i(x, y), ".")


static func cell_to_world(cell: Vector2i) -> Vector3:
	return Vector3(
		(float(cell.x) - float(WIDTH - 1) * 0.5) * CELL_M,
		0.0,
		(float(cell.y) - float(HEIGHT - 1) * 0.5) * CELL_M
	)


## Today's finds, shared out over the three side rooms, so never on the lift or the start,
## and never two on one cell. "note" is an index into NOTES, or -1 for a find with none.
static func _finds(world_seed: int, day: int, base: int, grid: PackedStringArray, rooms: Array[Rect2i]) -> Array:
	var count: int = MIN_FINDS + ZoneDepth.draw(base, 90, MAX_FINDS - MIN_FINDS + 1)
	var first_room: int = ZoneDepth.draw(base, 95, rooms.size())
	var page: int = ZoneDepth.draw(ZoneDepth.stream(world_seed, ZONE, DEPTH, 0), 40, NOTES.size()) + day * NOTES_PER_DAY
	var used: Array[Vector2i] = []
	var finds: Array = []
	for index: int in count:
		var free: Array[Vector2i] = []
		for option: Vector2i in ZoneDepth.floor_cells(grid, rooms[(index + first_room) % rooms.size()]):
			if not option in used:
				free.append(option)
		var cell: Vector2i = free[ZoneDepth.draw(base, 100 + index, free.size())]
		used.append(cell)
		var kind: String = NOTE_KIND if index == 0 else PhobosDepth.KINDS[ZoneDepth.draw(base, 200 + index, PhobosDepth.KINDS.size())]
		var note: int = -1
		if kind == NOTE_KIND:
			note = page % NOTES.size()
			page += 1
		finds.append({ "id": find_id(index), "kind": kind, "cell": cell, "note": note })
	return finds


static func find_id(index: int) -> String:
	return "d%d_f%d" % [DEPTH, index]


static func is_valid_find_id(text: String) -> bool:
	for index: int in MAX_FINDS:
		if text == find_id(index):
			return true
	return false


static func reward_credits(kind: String, dusty: bool = false) -> int:
	return PhobosDepth.apply_dust(PhobosDepth.reward_credits(kind) + EXTRA_CREDITS, dusty)


## What the taker is told: the pay (as PhobosDepth.reward_text, or no amount when `pay` is
## not one this kind can give), then the find's crew note if it has one.
static func taken_text(kind: String, pay: int, note: int) -> String:
	var line: String = "Took %s." % str(PhobosDepth.NAMES.get(kind, kind))
	if pay == reward_credits(kind, false):
		line = "Took %s: %s CR." % [str(PhobosDepth.NAMES.get(kind, kind)), SP811.integer(pay)]
	elif pay == reward_credits(kind, true):
		line = "Took %s: %s CR (dusty, %d %% cut)." % [str(PhobosDepth.NAMES.get(kind, kind)), SP811.integer(pay), PhobosDepth.DUST_CUT_PCT]
	return line if note < 0 or note >= NOTES.size() else NOTE_TEXT % [line, NOTES[note]]
