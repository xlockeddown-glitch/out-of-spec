class_name MarbleRing
extends RefCounted

const Mode := MinigameSettings.Mode
const CUPS := 3
const ROLL_S := 2.8

static func period(mode: int) -> float:
	return 6.0 if mode == Mode.RELAXED else 4.0

static func blur(mode: int) -> float:
	return 0.7 if mode == Mode.RELAXED else 1.0

# Zero is round. Other numbers put the bump at one of twelve clock positions.
static func deal(world: int, day: int, slot: int, level: int, mode: int = Mode.STANDARD) -> Dictionary:
	var roll := ZoneDepth.stream(world, "drip_marbles", slot, day)
	var face := ZoneDepth.draw(roll, 0, 100)
	var rarity := "legendary"
	for tier: String in MugCall.TIERS:
		face -= int(Fishing.rarity_weight(tier))
		if face < 0:
			rarity = tier
			break
	var bumps: Array[int] = []
	var bag: Array[int] = []
	for i: int in (8 if mode == Mode.SHARP else 6):
		bag.append(i)
		bumps.append(1 + ZoneDepth.draw(roll, i + 1, 12))
	var star := -1
	var count := CUPS + ZoneDepth.draw(roll, 10, 2) + int(level >= 25)
	for i: int in count:
		var pick: int = bag.pop_at(ZoneDepth.draw(roll, 11 + i, bag.size()))
		bumps[pick] = 0
		if i == 0 and rarity in ["rare", "legendary"]:
			star = pick
	return {"bumps": bumps, "star": star, "rarity": rarity,
		"period": period(mode), "blur": blur(mode)}

# Each roll appends three bits to a leading one, even when the first pick is zero.
static func accepts(row: Dictionary, mode: int, picks: int) -> bool:
	if mode == Mode.OFF:
		return picks == 0
	var seen := 0
	for i: int in CUPS:
		var pick := picks & 7
		if pick >= row.bumps.size() or row.bumps[pick] != 0 or seen & (1 << pick):
			return false
		seen |= 1 << pick
		picks >>= 3
	return picks == 1
