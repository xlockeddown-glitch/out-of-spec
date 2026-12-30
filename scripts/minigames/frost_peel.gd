class_name FrostPeel
extends RefCounted

const WAIT := 180
const LATER := "That patch of frost is gone."
const PULL_MS := 400

# `zone` gives another place its own streams. The farm uses none.
static func rarity(world: int, day: int, slot: int, zone: String = "") -> String:
	var roll := ZoneDepth.draw(ZoneDepth.stream(world, zone + "ribbon", slot, day), 0, 100)
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			return tier
	return "legendary"

# Each fork has exactly one unbroken crack. A rare second pass has its own forks.
static func forks(world: int, day: int, slot: int, level: int, mode: int, zone: String = "") -> Array[int]:
	var path: Array[int] = []
	if mode == MinigameSettings.Mode.OFF:
		return path
	var length := 9 + 3 * (int(level >= 10) + int(level >= 25))
	length += 3 * (int(mode == MinigameSettings.Mode.SHARP) - int(mode == MinigameSettings.Mode.RELAXED))
	var roll := ZoneDepth.stream(world, zone + "cracks", slot, day)
	for i: int in length * (2 if rarity(world, day, slot, zone) == "rare" else 1):
		path.append(ZoneDepth.draw(roll, i, 2))
	return path

# A leading one preserves even a string of all left turns. Off alone sends zero.
static func picks(path: Array[int]) -> int:
	var bits := int(not path.is_empty())
	for side: int in path:
		bits = bits * 2 + side
	return bits
