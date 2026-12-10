class_name PhobosDepth2
extends RefCounted
## Phobos depth 2 ("Station deck 2", slice 270): a second deck of rooms under Station
## deck 1, reached by the lift in deck 1's trunk. Pure layout from the integer hash of
## (farm seed, "phobos", 2, day), reseeded at 06:00, always reachable on foot. Walkable
## and lit only: no finds, no dust, no rewards, no save state. The 3D scene is PhobosDeep2.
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

## UI & HUD lines [PLACEHOLDER].
const TITLE_TEXT: String = "PHOBOS // STATION DECK 2"
const LIFT_UP_HINT: String = "Lift up to Station deck 1"
const AMBIENT_HINT: String = "Station deck 2. Nothing here yet; click the lift to go back up."
const TOO_FAR_TEXT: String = "Move closer."


## Depth 2 layout for `world_seed` on `day`:
## { "depth", "day", "grid" (PackedStringArray, WIDTH x HEIGHT), "start", "lift", "rooms" (Array[Rect2i]) }.
## Pure integer hash (ZoneDepth.stream / ZoneDepth.draw), never Godot RNG.
static func layout(world_seed: int, day: int) -> Dictionary:
	var base: int = ZoneDepth.stream(world_seed, ZONE, DEPTH, day)
	var picks: Array[int] = []
	var flips: Array[int] = []
	for slot: int in ROOM_SLOTS.size():
		picks.append(ZoneDepth.draw(base, 10 + slot, PIECES.size()))
		flips.append(ZoneDepth.draw(base, 20 + slot, 2))
	return layout_from(day, picks, flips, ZoneDepth.draw(base, 30, 2), ZoneDepth.draw(base, 31, 2))


## The layout for explicit draws: one PIECES index and one flip (0/1) per room slot, then the
## west and east drop shifts (0/1). `layout` hashes these; tests enumerate every combination.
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
