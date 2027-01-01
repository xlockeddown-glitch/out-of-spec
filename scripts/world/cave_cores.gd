class_name CaveCores
extends RefCounted
## Old crew drill cores in the Colony Mine. Placed by world seed and day, played on CoreRoll.
## CaveTurns runs the turns.

const ID := "cave_cores"
const AREA := MineCrawl.ID
const COUNT := 3
const NONE := Vector2i(-1, -1)
const SKILL := "earthworks"
const POSE := "turn"
const DEAL := "cave_core" # their own CoreRoll stream, so they give away nothing about the farm's
const OVER := CaveTurns.OVER
const MOVED := "The tunnel changed. Look for the core elsewhere."
const TAKEN := "Someone already joined this drill core today."
const BUSY := "Someone else is working on that core."
const LAPSED := "Your turn at that drill core ran out. Close this and start again."
const OTHER := "Finish at the other drill core first."
const AWAY := "Stand by the drill core in the mine."
const BLOCKED := "The path to the drill core is blocked."
const WRONG := "The bands still have a kink."
const HURRY := "Give the pieces a moment to settle."
const FINAL: Array[String] = [OVER, TAKEN, MOVED, LAPSED] # asking again cannot change these

# Floor cells off the nodes, meetings, marbles, pool, lever, door and cache. SHALLOW ones are
# open to everyone; DEEP ones lie behind the mine's lever door.
const SHALLOW: Array[Vector2i] = [Vector2i(6, 3), Vector2i(2, 5), Vector2i(4, 5)]
const DEEP: Array[Vector2i] = [Vector2i(8, 1), Vector2i(10, 1), Vector2i(8, 3), Vector2i(7, 5), Vector2i(8, 5)]
const WALL_STEP_M := 0.55


## The day's picks never depend on the door, so opening it moves no core and only adds one.
## `reach` is the area's walkable cells where the caller already has them.
static func place_all(farm: Node, day: int, reach: Dictionary = {}) -> Array[Vector2i]:
	var roll := ZoneDepth.stream(farm.world_seed, "cave_core_sites", 0, day)
	var wanted := 2 + ZoneDepth.draw(roll, 0, 2)
	var deep := ZoneDepth.draw(roll, 1, 2) == 1
	var pool: Array[Vector2i] = SHALLOW.duplicate()
	var out: Array[Vector2i] = []
	for i: int in SHALLOW.size():
		out.append(pool.pop_at(ZoneDepth.draw(roll, 2 + i, pool.size())))
	if wanted < COUNT:
		out[2] = NONE
	elif deep:
		var cell := DEEP[ZoneDepth.draw(roll, 5, DEEP.size())]
		if reach.is_empty():
			var state: WalkAreaState = farm.walk_area_state(AREA)
			reach = state.reachable(state.area.spawn_cell)
		out[2] = cell if reach.has(cell) else NONE
	return out


static func place(farm: Node, slot: int, day: int) -> Vector2i:
	if slot < 0 or slot >= COUNT:
		return NONE
	return place_all(farm, day)[slot]


## A core rests against a wall, out of the walking line.
static func center(cell: Vector2i) -> Vector3:
	# front walls first: clear of the pool's label
	var way := CaveTurns.wall_side(AREA, cell, [Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT])
	return WalkArea.get_area(AREA).cell_to_world(cell) + Vector3(way.x, 0, way.y) * WALL_STEP_M


static func done(farm: Node, slot: int, day: int) -> bool:
	return CaveTurns.done(farm.cave_cores, slot, day)


static func deal(farm: Node, slot: int, day: int, level: int, mode: int) -> Dictionary:
	var row := CoreRoll.deal(farm.world_seed, day, slot, level, mode, DEAL)
	return {"row": row, "source": "core_" + row.rarity,
		"wait": 0 if mode == MinigameSettings.Mode.OFF else CoreRoll.MIN_MS * row.starts.size()}


static func accepts(dealt: Dictionary, mode: int, picks: int) -> bool:
	return CoreRoll.accepts(dealt.row, mode, picks)
