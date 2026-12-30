class_name CaveFrost
extends RefCounted
## Frost strips on the walls of the Ice Caves. Placed by world seed and day, played on FrostPeel.
## CaveTurns runs the turns.

const ID := "cave_frost"
const AREA := IceCrawl.ID
const COUNT := 3
const NONE := Vector2i(-1, -1)
const SKILL := "scavenging"
const POSE := "peel"
const DEAL := "cave_" # their own FrostPeel streams, so they give away nothing about the farm's
const OVER := CaveTurns.OVER
const MOVED := "The way there changed. Look for frost on another wall."
const TAKEN := "Someone already peeled this strip today."
const BUSY := "Someone else is peeling that strip."
const LAPSED := "Your turn at that strip ran out. Close this and start again."
const OTHER := "Finish the other strip first."
const AWAY := "Stand by the frost in the Ice Caves."
const BLOCKED := "The path to the frost is blocked."
const WRONG := "The crack stops short."
const HURRY := "Give the curl a moment."
const FINAL: Array[String] = [OVER, TAKEN, MOVED, LAPSED] # asking again cannot change these

# Floor cells below or beside a wall the camera sees, off everything else that has a prompt.
# The first two strips are open to everyone; DEEP ones lie behind the frozen door or the beam's.
const FIRST: Array[Vector2i] = [Vector2i(3, 2), Vector2i(3, 5)]
const SECOND: Array[Vector2i] = [Vector2i(5, 5), Vector2i(6, 5)]
const DEEP: Array[Vector2i] = [Vector2i(7, 1), Vector2i(8, 1), Vector2i(17, 3), Vector2i(14, 7), Vector2i(3, 9), Vector2i(5, 9)]
const WALL_STEP_M := 0.72


## The day's picks never depend on the doors, so opening one moves no strip and only adds one.
static func place_all(farm: Node, day: int) -> Array[Vector2i]:
	var roll := ZoneDepth.stream(farm.world_seed, "cave_frost_sites", 0, day)
	var third := NONE
	if ZoneDepth.draw(roll, 0, 2) == 1:
		var cell := DEEP[ZoneDepth.draw(roll, 1, DEEP.size())]
		var state: WalkAreaState = farm.walk_area_state(AREA)
		if state.reachable(state.area.spawn_cell).has(cell):
			third = cell
	return [FIRST[ZoneDepth.draw(roll, 2, FIRST.size())], SECOND[ZoneDepth.draw(roll, 3, SECOND.size())], third]


static func place(farm: Node, slot: int, day: int) -> Vector2i:
	if slot < 0 or slot >= COUNT:
		return NONE
	return place_all(farm, day)[slot]


static func wall(cell: Vector2i) -> Vector3:
	var way := CaveTurns.wall_side(AREA, cell, [Vector2i.UP, Vector2i.LEFT])
	return Vector3(way.x, 0, way.y)


static func center(cell: Vector2i) -> Vector3:
	return WalkArea.get_area(AREA).cell_to_world(cell) + wall(cell) * WALL_STEP_M


static func deal(farm: Node, slot: int, day: int, level: int, mode: int) -> Dictionary:
	var path := FrostPeel.forks(farm.world_seed, day, slot, level, mode, DEAL)
	return {"path": path, "source": "frost_" + FrostPeel.rarity(farm.world_seed, day, slot, DEAL),
		"wait": FrostPeel.PULL_MS * path.size()}


static func accepts(dealt: Dictionary, _mode: int, picks: int) -> bool:
	return picks == FrostPeel.picks(dealt.path)
