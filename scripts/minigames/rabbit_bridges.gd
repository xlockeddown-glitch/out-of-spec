class_name RabbitBridges
extends RefCounted

const WAIT := 180
const LATER := "The rabbits went home."
const RUNS := 4
const HOP_SECONDS := 2.4

# Each bit swings one bridge up or down. The gates change after each crossing.
# For the family both gates open, but only one trail has room for two abreast.
static func deal(world: int, day: int, slot: int, level: int) -> Dictionary:
	var roll := ZoneDepth.stream(world, "rabbits", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(tier))
		if face < 0:
			rarity = tier
			break
	var count := 2 + int(level >= 10) + int(level >= 25)
	var choices := 1 << count
	var start := ZoneDepth.draw(roll, 1, choices)
	var routes: Array[int] = []
	var last := start
	for i: int in RUNS:
		last ^= 1 + ZoneDepth.draw(roll, 2 + i, choices - 1)
		routes.append(last)
	return {"count": count, "start": start, "routes": routes, "rarity": rarity,
		"family": ZoneDepth.draw(roll, 6, RUNS) if rarity in ["rare", "legendary"] else -1,
		"asleep": ZoneDepth.draw(roll, 7, 6) == 0}

static func flip(bridges: int, i: int) -> int:
	return bridges ^ (1 << i)

# Keep a leading one so even a run of all upper bridges must be sent in full.
static func accepts(row: Dictionary, mode: int, picks: int) -> bool:
	if mode == MinigameSettings.Mode.OFF:
		return picks == 0
	for i: int in range(RUNS - 1, -1, -1):
		if (picks & 15) != row.routes[i]:
			return false
		picks >>= 4
	return picks == 1
