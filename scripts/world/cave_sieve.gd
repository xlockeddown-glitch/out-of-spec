class_name CaveSieve
extends RefCounted
## Wet grit left by the pools in the Aquifer galleries.

const ID := "cave_sieve"
const AREA := AquiferCrawl.ID
const COUNT := 3
const NONE := Vector2i(-1, -1)
const SKILL := "earthworks"
const POSE := "sift"
const DEAL := "cave_sieve"
const MOVED := "The grit has moved."
const TAKEN := "Someone already sifted this pile today."
const BUSY := "Someone else is sifting that pile."
const LAPSED := "Your turn at that pile ran out."
const OTHER := "Finish the other pile first."
const AWAY := "Stand by the wet grit in the Aquifer."
const BLOCKED := "The path to the grit is blocked."
const WRONG := "Check the pieces in your sieve."
const HURRY := "Let the grit settle first."
const FINAL: Array[String] = [CaveTurns.OVER, TAKEN, MOVED, LAPSED, CaveTurns.HANDS]

# Dry banks on the entry side of the sluice. The drain never moves them.
const WEST: Array[Vector2i] = [Vector2i(1, 2), Vector2i(1, 4)]
const EAST: Array[Vector2i] = [Vector2i(4, 2), Vector2i(4, 4)]
const NORTH := Vector2i(3, 1)


static func place_all(farm: Node, day: int) -> Array[Vector2i]:
	var roll := ZoneDepth.stream(farm.world_seed, "cave_sieve_sites", 0, day)
	return [WEST[ZoneDepth.draw(roll, 0, WEST.size())], EAST[ZoneDepth.draw(roll, 1, EAST.size())],
		NORTH if ZoneDepth.draw(roll, 2, 2) == 1 else NONE]


static func place(farm: Node, slot: int, day: int) -> Vector2i:
	return place_all(farm, day)[slot] if slot >= 0 and slot < COUNT else NONE


static func center(cell: Vector2i) -> Vector3:
	# Close to the water, so the marbles bowls by the walls keep room for their own prompt.
	var bank := Vector3.RIGHT * 0.5 if cell in WEST else Vector3.BACK * 0.5 if cell == NORTH else Vector3.LEFT * 0.5
	# The east piles also shift out from under the pool's and the inlet's signs.
	if cell in EAST:
		bank += Vector3.FORWARD * (1.0 if cell == EAST[0] else 0.5)
	return WalkArea.get_area(AREA).cell_to_world(cell) + bank


static func deal(farm: Node, slot: int, day: int, level: int, mode: int) -> Dictionary:
	var row := SieveRound.deal(farm.world_seed, day, slot, level, mode, DEAL)
	return {"row": row, "source": "grit_" + row.rarity, "wait": row.ms, "good": SieveRound.find(row.rarity)}


static func accepts(dealt: Dictionary, _mode: int, picks: int) -> bool:
	return picks == SieveRound.answer(dealt.row)
