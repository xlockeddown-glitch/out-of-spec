class_name SieveRound
extends RefCounted

const Mode := MinigameSettings.Mode
const WAIT := 180
const LATER := "That scoop is over."
const MOVED := "The grit has moved."
const MESH := ["Wide", "Fine", "Silk"]
const SCOOPS := 3
const DIRECTIONS := ["Left", "Forward", "Right"]

# Each scoop visits all three edges. The final digit is the star's position
# among the three pieces left on the mesh. The first 1 preserves leading zeros.
static func deal(world: int, day: int, slot: int, level: int, mode: int, stream: String = "sieve") -> Dictionary:
	var base := ZoneDepth.stream(world, stream, slot, day)
	var roll := ZoneDepth.draw(base, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		roll -= int(Fishing.rarity_weight(tier))
		if roll < 0:
			rarity = tier
			break
	var slow := rarity in ["rare", "legendary"]
	var mesh := int(level >= 10) + int(level >= 25)
	var rocks := 3 if mode == Mode.RELAXED else (5 if mode == Mode.SHARP else 4)
	var beat := 2.0 if slow else 1.25
	var spring := ZoneDepth.draw(base, 1, SCOOPS * rocks) if ZoneDepth.draw(base, 2, 7) == 0 else -1
	var moves: Array[int] = []
	if mode != Mode.OFF:
		for scoop: int in SCOOPS:
			var tag := 10 + scoop * 10
			var start := ZoneDepth.draw(base, tag, 3)
			var step := 1 + ZoneDepth.draw(base, tag + 1, 2)
			for i: int in rocks:
				if i >= 2:
					step = 1 + ZoneDepth.draw(base, tag + i, 2)
				moves.append(start)
				start = (start + step) % 3
			moves.append(ZoneDepth.draw(base, tag + 6 + mesh, 3))
	return {"moves": moves, "rocks": rocks, "mesh": mesh, "beat": beat, "spring": spring, "rarity": rarity,
		"ms": 0 if moves.is_empty() else roundi(beat * 1000) * rocks * SCOOPS}

static func answer(row: Dictionary) -> int:
	var picks := 0 if row.moves.is_empty() else 1
	for move: int in row.moves:
		picks = picks * 3 + move
	return picks


static func find(rarity: String) -> String:
	return "crystal_ore" if rarity in ["rare", "legendary"] else "stone"
